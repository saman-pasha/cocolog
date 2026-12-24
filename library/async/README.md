# library(async) — Go's go, yield, await and channels as green threads

`library/async.pl` is the clauses; the engine is `lib/green.cicili`, a
compiled-in module registered as `green` (no `.so` to build). It is TIER 1
SINCE 2.8.0: `lib/library.cicili` preloads it at start-up, so async
coroutines are on by default and `use_module(library(async))` is a no-op.
The lesson is `tutorials/library/54-async.pl`, the case `test/async.pl`, and
the numbers below are `bench/concurrency.sh`'s Concurrency Runs A-C.

Since it is tier 1, its names are GLOBAL: a program's own predicate named
`go/1,2`, `yield/0`, `await/1,2`, `await_all/1`, `async/2`, `future_ready/1`
or `channel/1,2,3`, `channel_send/2`, `channel_recv/2`, `channel_close/1`,
`async_workers/1` is
shadowed by the library's (the 2.8.0 suite's window and flowdebug fixtures
were renamed `rec` for it).

## The surface

    async_run(:Goal)                 run Goal as green thread 0
    async_run(:Goal, -Result)        ... and answer the goal as instantiated
    go(:Goal) / go(:Goal, -Id)       start a green thread
    yield/0                          give the scheduler its turn now
    await(+Id) / await(+Id, -Result) join; rethrow its exception
    await_all(+Ids)
    async(:Goal, -Future)            go/2's future spelling
    future_ready(+Id)
    channel(-C) / channel(+Size, -C) a rendezvous (0) or a buffered queue
    channel_send(+C, +Term)          blocks when full
    channel_recv(+C, -Term)          blocks when empty; fails when closed
    channel_close(+C)
    async_workers(-N)                the workers a world has, or would start

A result is the goal as instantiated, in canonical text:

    ?- async_run((go(member(X, [a,b,c]), F), await(F, R)), Answer).
    Answer = (go(member(a,[a,b,c]),0), await(0,member(a,[a,b,c]))).

The caller's `X` is not bound: the answer is a copy. A thread that fails
makes `await` fail; one that throws makes it throw the same ball; a deadlock
(every thread blocked, the main one not ended) is raised at `async_run`,
where the program can catch it. Everything runs under `async_run/1,2`; a
`go/1` outside it says so by name.

## The model

A green thread is a **machine of its own in a world of one worker a
core** (2.9.3, as Go's GOMAXPROCS defaults to NumCPU; `COCOLOG_GREEN_WORKERS`
overrides it -- it was eight workers through 2.9.2): the caller's thread
is worker 0 and the other N-1 are OS threads. `async_workers/1` (2.15.0)
answers N: inside a world the workers it has, whatever the variable says
since; outside one the workers the next `async_run/1` would start,
`COCOLOG_GREEN_WORKERS` if it gives a positive count and the cores online
otherwise, 256 at most. A program sizes its work from it, never from a
number: children take workers 1, 2, ... round robin and the N-th wraps to
worker 0, the main's own, so which child shares the main's worker is a fact
about N (lesson 54 starts one child a worker; its first shape, eight
children, took the eighth to be worker 0's, and on a three-core machine it
was not). It is a journal portal, as getenv/2 is. THE WORLD RUNS OVER THE CALLER'S ONE STORE (2.9.0): every worker,
and so every task's machine, is over the store and the machine the host
owns, so a write a task makes — `assertz/1`, `asserta/1`, `retract/1`,
`dynamic/1`, `abolish/1`, `nb_setval/2` — is the caller's, the main
thread's and the host's, with no copy and no replication. A task is pinned
to the worker it was born on. THE NAME TABLES ARE SHARED (2.8.1): all
the base machines alias the HOST'S ONE atom, functor, string, float, big
and rat table. A world names mutex serializes the six table mutations,
which sync a machine's fields by generation (`tgen`) and publish to the
root; value reads stay lock-free from the run-start sync; while the tables
are shared, a growth allocates a new array and never frees the old one, so
a synced pointer stays valid (a stated leak); the alias list the tasks
link into is under the same mutex. A spawn copies nothing: it is a heap, a
trail, a choice stack and an engine.

**A WRITE STOPS THE WORLD.** The store is one, and a reader walks it with
no lock, so a store mutation — the asserts and the retract, `dynamic`,
`abolish`, `nb_setval`, and the metadata a first call makes (a predicate
created, a clause compiled, an argument index built, a sweep) — takes the
pre-write barrier FIRST: every other worker acknowledges at its safe point
(its loop's top, or the wait inside a write of its own) and stops; the
writer changes the store with no lock held; the end releases the world.
The writer's own `coco_pred_make` and `coco_clause_code` re-check their
lock-free finds once the world is stopped (the predicate a reader's call
may have created meanwhile). A write nested inside another's barrier is
covered by the outer one. THE STORE'S MACHINE LIST (2.9.1) -- every task's
machine, listed for the frame walk -- has a mutex of its own: a link runs
on a task's worker outside the world lock and an unlink runs as a task
finishes, sometimes under it, and the two raced the list into a cycle (a
hang) or onto a freed machine (a SIGSEGV). The store's frame walk visits every machine the
store lists, so a suspended task's open call counts as an open call for
the logical update view. The cost is a stop and a wake per write; the work
lane below measures the shape.

Terms cross in canonical text through a channel, and a result crosses as
the goal term.

The scheduler is **M:N at a step quantum**: each worker picks the ready
tasks pinned to it, and a task that never yields is stopped at 10,000
steps (the engine's limit path, the continuation flushed and resumed), so
it cannot hold its worker; a foreign call still can. A world holds
**1024 tasks and 64 channels**, and any number of its tasks may wait on one
channel. A worker with nothing to run waits on its own condition variable;
a deadlock (every task blocked, the main not ended) is raised at
`async_run/1,2`.

**THE WORLD ENDS WHEN ITS MAIN TASK ENDS** (3.62.1), as a Go program ends
when `main` returns: every worker leaves at its next safe point -- its
loop's top, a write in flight acknowledged first -- whatever else is ready,
and a task still running stops where its quantum does. `await/1,2` what
must finish. A task that calls `halt/0,1` ends the world too, and the halt
is the process's, as it is from any other nested search (3.57.0).

The engine's side is small: a thread is a `coco_machine` + `coco_engine` +
`coco_store`; a cooperative stop writes 128 into the engine's `halted` cell
(the green code, below the signal range), `coco_halted_step` flushes the
continuation and stops the run, and the scheduler resumes by calling
`coco_engine_next` again. The continuation is on the machine's heap, not the
C stack, so a green thread needs no stack copying.

THE 2.8.0 SCHEDULER BUGS (2.8.1). `await`/`send`/`recv` set a task's
block and wait_on under the world lock but its state only later, in the
run's rc-0 handler: a target finishing in that window woke nobody, and the
waiter slept on a done task -- a false `resource_error(deadlock)` in the
light lane. The state is set with the block inside the builtin's lock now,
and an already-woken task is left alone. And with the host as the single
root the alias list was unlocked: a lost link left a freed machine on it,
and a later `coco_frames_on`/free walk over it was a use-after-free or a
cycle. It takes the names mutex. A per-worker wake generation and a
deadlock check after any block are in as well.

**A WAITER'S CELL IS ROOTED (2.10.1).** `coco_g_resume` read the status text
while the waiter's cell was an unrooted heap index. A collection during that
read could move the cell, so a deadlock -- whose status is the largest term
the scheduler builds -- occasionally resumed with "failed" instead of its
ball: 3 runs in 100 of `test/async.pl` on the 2.10.0 binary, and one of them
a SIGSEGV. The cell is a heap root across the read now; 100 runs of the case
are green, and the case `test/async.pl` has the deadlock check it always had.

The status of a thread is a text term the scheduler carries:

    '$async'(ok, Goal)   first solution, the goal instantiated
    '$async'(failed)     it failed
    '$async'(error, Ball) it threw Ball
    '$async'(closed)     a channel closed under a receive

A waiter's `await`/`recv` records the cell its status argument stands in;
the scheduler unifies the status there before the waiter resumes. Channels
are queues of text; an unbuffered channel is a rendezvous, a buffered one a
ring of the size asked.

## Performance: green versus OS threads

The answer depends on the question, and `bench/concurrency.sh` asks both.

**Work lanes** — the same `spin` (M steps) in N units, 8 units, 1,000,000
steps each, on a 16-core Intel Mac, cocolog 2.9.3 (Concurrency Run G: a
world of one worker a core -- 16 here, as Go's GOMAXPROCS -- and the store
lanes' first compiles warmed; Runs A-F are in bench/README.md -- the ONE
STORE with a lock-free name intern: every worker over the caller's store,
a write stops the world before it lands, reads take no lock, and an
intern HIT takes no mutex and moves no generation):

| lane | wall |
|---|---|
| serial | 444.9 ms |
| real threads (library(thread), 8 OS threads) | 174.3 ms |
| green threads (library(async), 8 green threads on 16 workers) | 172.6 ms |
| goroutines (Go, 8) | 98.0 ms |
| rust threads (std::thread, 8) | 94.9 ms |
| coroutines (asyncio, 8) | 588.8 ms |

The green lane EQUALS the real threads' (172.6 against 174.3; Run C: 440.7
against 173.0): the cloned stores are gone and a read takes no lock.
`time` reports about 415 % CPU and one unit takes 0.119 s against eight
units' 0.149 s (Run D, eight workers) -- nearly flat, so the work is
parallel; eight serial units take 0.461 s. Goroutine's and Rust's walls are not cores comparisons:
both compile the loop to a few nanoseconds an iteration, so their lanes
measure their loops and process starts (Rust's binary alone answers the
work in 0.05 s). Real threads, goroutines and Rust threads win a
CPU-bound wall; the M:N model's win is that a blocking task no longer
holds every other task's core.

**Store lanes** — N green threads probing one durable store, against Go
goroutines over SQLite: 8 units x 20,000 keyed lookups over 10,000 rows,
the store seeded outside the timed region and the rows fetched AND
COMPILED once by the host before the world starts (`store_warm`):

| lane | wall | per lookup |
|---|---|---|
| goroutines over SQLite (8 connections, PRIMARY KEY) | 164.9 ms | 1.03 us |
| green over `--embed` (MVCCS in the process) | 160.6 ms | 1.00 us |
| green over `--kb` (MVCCS over TCP) | 187.7 ms | 1.17 us |

All three summed to 79,920,000. EACH UNIT'S PROBES RUN IN ONE TRANSACTION
on both sides -- a task's thread has a session with its transaction open
across the unit's reads, and the SQLite goroutine opens one too
(autocommit was 391.6 ms in the first run). A KEYED LOOKUP COSTS THE SAME
IN GREEN AS IN SQLITE (1.00 against 1.03 us); the green lane's wall is
the fetch and compile of the 10,000 rows plus the world, then 160,000
in-memory clause reads with no lock, and SQLite reads its index per probe
from the page cache.

**RUN G'S CORRECTION, and why Runs D-F's store lanes are not comparable to
it**: `store_warm` took ONE solution of `skv(_, _)` (`ignore'), so the
host fetched the 10,000 rows but compiled one clause; each task's first
selection of each of the other 9,999 compiled it under the write barrier,
with every worker acknowledging -- a cost of the worker count, not of a
lookup (the lane was 1.17 s at 8 workers and 2.7 s at 16 before the fix;
the barrier writes of one 16,000-probe run fell from 7,571 to 26). The
warm now takes every solution (`forall'), so the compiles happen on the
host before the world, as SQLite's PRIMARY KEY is built at the seed, and
the lane measures the probes.

**Light lanes** — many short tasks that do `true` and are joined, then the
same with a yield each round. This is creation and switch cost, where green
is supposed to win:

| lane | per task | per yield |
|---|---|---|
| real threads (1,000) | 125.97 us | 16.11 us (mutex handoff) |
| green threads (10,000; batches of 1023) | 25.99 us | 6.54 us (`yield/0`) |
| goroutines (Go, 10,000) | 10.02 us | 1.25 us (`Gosched`) |
| rust threads (std::thread, 1,000) | 120.17 us | 12.10 us (`yield_now`) |
| coroutines (asyncio, 10,000) | 22.84 us | 3.70 us (`sleep(0)`) |

Run D's light-green lane was 3.6x Run C's 13.89 us a task: `coco_intern_len`
took the world names mutex on every goal text read even when the atom was
already in the table, and its end PUBLISHED, moving the generation so
every other machine resynced. 2.9.2 made the hit lock-free (a miss takes
the mutex and rechecks, and unlocking a look that found the name moves no
generation): 25.99 us a task and 6.54 a yield in Run G, Run C's 5.83 a
yield within this box's drift, with the lane's CPU down from ~550 % to
~265 %.

Rust's std::thread is one OS thread a task, the real lane's model:
120.17 us a task, below the real lane's 125.97 because a cocolog thread
carries a machine and a store, and 12.10 us a yield (`thread::yield_now`)
against the mutex handoff's 16.11. Green is **~4.6x cheaper per task** than
a Rust thread (25.99 against 120.17) and 4.8x than a cocolog OS thread,
and **~1.9x cheaper per yield** than Rust's and 2.5x than the mutex
handoff; Go's goroutine is 2.6x cheaper a task than green's still, and
`Gosched` 5.2x cheaper than `yield/0` now, where the 2.7.0 one-scheduler
model measured 1.07 us. The
world pays a lock at every yield and every spawn; the 1023-task batch
makes the world's setup cost small per task but not nothing. The
counts differ by lane (the OS lanes are capped at 1,000 on this Mac, whose
user-process limit is 2,784, and a cocolog thread carries a machine and a
store), so the per-task and per-yield columns are the comparison, not the
wall alone.

**On Linux** (Concurrency Run H, cocolog 3.62.3, a four-vCPU Emerald
Rapids microVM, a world of four workers, the median of three harness runs):
the green work lane BEATS the OS threads' (85.8 against 97.7 ms; serial
256.1), a green task costs 11.84 us and a yield 3.63 -- 22 and 10.5 times
cheaper than a cocolog OS thread's 256.71 and its mutex handoff's 38.08, a
task 3.1 times cheaper than a Rust thread's 36.40 -- and Go's goroutines
are 15 times cheaper a task still (0.78 us). A Linux process starts in a
few milliseconds, so the store lanes' walls there are mostly what comes
before the probes (SQLite's goroutines 32.5 ms, the green tasks over
`--embed` 72.5): with the fixed cost apart a lookup costs a green task
0.23 us against a SQLite goroutine's 0.19, and the fixed cost is cocolog's
start, the store's open, the warm and the world, 32 ms against 6.

**Run I** (cocolog 3.78.16 and 3.78.17, the same box two weeks on and a
quarter slower): 3.78.16's store lane had grown to 1.10 times 3.62.3's
time, and 1.23 with the lookups the bulk of it, at the same instructions
-- the workers were writing lines they all read. An environment's entry
stored a mark into its clause's code, a clause frame's push stored one
into its predicate, and a code a task compiled lay in its worker's arena
beside what that task wrote at every step. 3.78.17 stores neither mark at
a call and puts a code compiled in a world on cache lines of its own
(STATUS.md, 3.78.17). In ten rounds in rotation its store lane takes 0.76
of 3.78.16's time and 0.89 of 3.62.3's (0.48 and 0.67 with the lookups the
bulk of it), and a loop of eight tasks backtracking over one predicate 0.47
and 0.33; with the fixed cost apart a lookup over `--embed` costs 0.23 us
against a SQLite goroutine's 0.26 in the same sitting, where 3.78.16's
cost 0.36. The work and light lanes are level with 3.78.16's, whose green
task cost 9.52 us with the start apart and a yield 2.32: 61 times cheaper
than a cocolog OS thread and 5.9 times cheaper than a Rust thread, with
Go's goroutine 17 times cheaper still (bench/README.md, Concurrency Run I).
3.78.18 takes out one more store a call made: the slow way's note that
a predicate was called, which every call of a meta-predicate stored. Eight
tasks calling one meta-predicate four times a turn took 1.6 to 1.7 times
eight calling one each, and take what those do now. 3.78.19 takes out the
last: a call of a predicate with dead clauses stored what it owed their
sweep into the predicate, and eight tasks calling one that a frame kept
from its sweep took 2.3 to 2.8 times eight calling one each at four calls
a turn, and 0.9 now -- the task's machine holds the count and puts it in
64 at a time. The metadata a task builds -- argument tables, deep-index
nodes, an index built again -- is made in 128-byte blocks of whole lines
while a world runs (3.78.19, at the owner's word), though it shared no line
where it was measured, with or without them (STATUS.md, 3.78.18 and
3.78.19). 3.78.20 takes out the barrier a try at that sweep stopped the
world with: a frame open on the dead in a machine that stands still -- the
caller's own, the host's, a task no worker is running -- turns the try down
without one, and a caller beside a long findall/3 no longer waits for it
(0.55 s to 0.0004). 3.78.21 asks the tasks that run rather than stop them:
each answers at its next standstill whether it holds a frame on the dead,
the try is turned down until every answer is in, and a caller beside a
holder inside a long findall/3 no longer waits for it either (0.55 s to
0.0004); a task asleep in a foreign call or inside its nested wait stands
still and is walked, not asked. And the count goes in a sixteenth of what
the next try needs at a time, four predicates' at once: the put every 64
calls was the shared side's last 4 to 11 % at four calls a turn (1.05 to
0.96), and a loop over two such predicates, which put it in at every call,
took 2.7 to 3.2 times eight with a pair each and takes 0.95 to 1.12.

**One core**: `real1` runs the real work lane under `taskset -c 0` on Linux,
the like-for-like scheduler comparison with the world's workers. In Run H's
ten rounds in rotation, on one core eight OS threads take 1.20 times the
serial lane's time (319.8 against 265.6 ms, medians) and eight green tasks
1.05 times with the world's four workers sharing the core and 1.06 with
one (279.8 and 281.6 ms). The Mac has no taskset and the lane says SKIP
there; the green work lane above is the sixteen-worker number on that box,
and its CPU says the cores are used.

The harness rebuilds the Go and Rust binaries once (`go build`; `rustc
-O`, and the Rust lane SKIPs by name without it), resolves the Python
behind a pyenv shim (the shim alone is ~1.7 s), throws the first run of
each lane away, and refuses a lane whose answer is not `answer(done)`.
The green world's size is the machine's (`COCOLOG_GREEN_WORKERS` overrides
it); the harness prints the core count it ran on, and the Go and Rust
lanes take the same cores, so the work lanes compare like with like.

## Toward Go's small-stack shared-heap goroutine

Go's goroutine is a small growable stack and a shared heap, scheduled M:N
over OS threads. Could cocolog's green threads be that? In stages, yes; not
as they stand.

* **The C stack is not the blocker.** The Prolog continuation is on the
  machine's heap (`'$k'` frames, environments), not on the C stack; the
  engine stops cleanly at a builtin/safe point, and the scheduler resumes by
  calling the loop again. A small stack is the engine's shallow C usage, not
  a goroutine stack to copy. The per-goroutine machine's heap can start
  small and grow.
* **A single shared Prolog heap is not compatible with the current
  backtracking.** The heap is stack-disciplined: a choice point's mark
  truncates everything above it on backtracking, and another goroutine's
  cells above that mark would be truncated with it. Go's exact shared heap
  would require a garbage-collected heap with relocation, or per-goroutine
  regions addressed through a region id — a rewrite of the term layer, not
  an option for this library.
* **A shared STORE with per-goroutine heaps is the feasible middle.** The
  knowledge base is already a separate cell array (`coco_store`), and a
  store is shared by clauses, not by the stack. The next step is:
  1. a shared atom/functor table (the machine's interning fields become a
     pointer to a shared table; store clauses' atom ids mean the same to
     every goroutine);
  2. a store-level registry of the green machines, so the logical update
     view's walks (`coco_frames_on`, the tombstone stamps, the sweeps)
     see every goroutine's frames, not just the writing machine's;
  3. a spawn that creates only a small machine + engine and copies the goal
     — no store snapshot. Asserts become visible across goroutines, and the
     light lane's per-task cost drops by the snapshot.
  That is a medium engine change (the store's multi-machine frame tracking
  is the delicate part), and it is the design to reach for next.
* **M:N over the cores is a further, larger step.** The store and the
  engine are single-threaded; running green threads on several OS threads
  needs locking or atomics in the store and the engine — the reason
  `library(thread)` gives every thread its own store and shares nothing.
  The green scheduler is one OS thread. The Go lane's cores are not
  matched by this library.
* **Preemption at step boundaries is possible now.** The green stop (128)
  is a clean stop/resume path; the engine's `max_steps` limit is the
  `cocolog step` freeze scheduler's stop, and a direct continuation after
  "inference limit reached" restarts the clause (found by
  `between(1,2000,_), fail`). A future quantum should count steps and stop
  with the green code, not use `max_steps`.
* **The task cap** is 1024 a world (2.8.0), fixed in the world's arrays;
  a spawn copies nothing, the world's clones are paid once at
  `async_run/1,2`.

So: the exact Go model (one shared heap, small copied stacks, M:N) is not a
small change to this engine. It is the target of the stages below, a
staged engine-concurrency project, and the stages are:

1. **Shared names and store, per-goroutine heaps.** The machine's atom,
   functor, string, float, big and rat tables move behind one shared
   `coco_names` (an rwlock for intern/grow; the engine's hot paths keep
   their cached ids). Every green machine is a heap, a trail, a choice
   stack and an engine over the shared names and the caller's store; a
   spawn copies the goal and nothing else. The store's writes are refused
   until stage 2, so the shared store is read-only.
2. **A concurrency-safe store.** Stable clause identity and order (an
   asserta must not shift another goroutine's clause index), per-predicate
   atomic frame bookkeeping replacing the `framed` writes, atomic
   publication of a compiled clause and of an argument index, a global lock
   for the rare writes, and a stop-the-world barrier for asserta, retract
   and compaction. The reader stays lock-free on the cached paths; the
   update view's tombs and sweeps learn every machine's frames.
3. **M:N.** Worker OS threads, each a scheduler over its own run queue; a
   task's machine may migrate because its terms name the shared tables;
   cross-worker await and channels under a lock; the main task on the
   caller's thread. The store's single connection and hooks are serialized
   under the write lock.
4. **Proof by the suite and the benchmark**: the work lane's green tasks
   must use the cores, the light lane must keep its per-task cost, and the
   full suite (with a server) must be green.

The tree NOW holds stages 1-3: the M:N world (2.8.0, one worker a core
since 2.9.3), the shared names table (2.8.1), and the ONE SHARED STORE
with the pre-write barrier (2.9.0). A spawn copies only its goal; the caller's store is every task's
store; every store mutation and every piece of metadata a first call makes
stops the other workers at their safe points, changes the store, and
releases them. The per-task heaps answer the shared-heap question without
a relocating heap; the tables' reclamation and the store's compaction stay
suspended while a world runs. Stage 4 is the proof: the suite, and a
benchmark of the work and light lanes on this model. 2.6.0's released
library was the per-spawn-snapshot model, 2.7.0's the shared-store single
scheduler, and 2.8.0's the cloned M:N world.

## What CivV measured (2026-10-22)

CivV's `ASKS.md` §4 ran this library on a real turn, `saves/default`, round 10,
`--local`, on a 16-core Intel Mac, and the numbers decide where green
threads are useful:

| work (one process) | unthreaded | green |
|---|---|---|
| 20,000 `nb_setval/2` | 6 ms | 1,785 ms (16 workers), 337 ms (4), 163 ms (2) |
| 4 x `spin(2,000,000)`, no writes | 322 ms | 103 ms (4+ workers) |
| the same 23 `ai_order/2` decisions | 4 ms | 7 ms |

**Reading is where green wins** -- 3x across four workers. **A write stops
the world**, and a CivV decision writes its caches, so the same decisions
are slower in a green task than one at a time. With the main task inside a
blocking foreign call (a `channel_recv/3` with a timeout, the shape of a
raylib frame in `EndDrawing`), 20,000 writes took **81 seconds**: a worker
inside a foreign call does not reach a safe point until it returns, and
the writer waits for it. **That was before 2.10.1's foreign-call handshake.**
A module wraps a blocking C call that touches no part of the store in
`coco_g_foreign_begin` / `coco_g_foreign_end`; the writer need not wait for
that worker, and the call's end acknowledges and waits for any write still
in flight before the worker reads the store again. `library(ray)` marks
`EndDrawing`, the frame's wait, and `library(thread)` marks its channel
sends and receives, mutex locks and condition waits, so a green write now
runs during the wait instead of after it. A call that does touch the store
must not declare itself this way.

The `await/2` failure CivV found in the same section is fixed (2.10.1).
`findall/3` and `forall/2` run their goal on a nested engine whose search
cannot be suspended; a blocking `await` there used to return as "no more
solutions", so every task placed back on worker 0 after the other
workers had taken one each failed to join. A blocking call inside a
nested search now waits inside the builtin, running the worker's ready
tasks, and returns its answer. The exact repro -- 10, 15, 16, 23 and 40
tasks, spawned and awaited -- answers all of them, on 1, 4 and 16
workers (measured); `test/async.pl` holds the nested-await case and a
world of one worker.

## Floats in a green world were quadratic (2.11.0)

CivV's float benchmark (`ASKS.md` §4, Ask 3) makes a fresh float each
iteration; on 2.10.1 it measured **21,864 ms** for 20,000 `float_new` terms and
**21,395 ms** for 20,000 `float_same` terms in a green child, against 8 ms
outside a green world. The cause was not floats: the green world's shared
table growth, `coco_tbl_grow`, lacked the ordinary `coco_grow` test that the
requested entry already fits. Every new float therefore allocated a new
array and copied the whole table -- `cap` entries for a need of `len + 1` --
so 20,000 entries copied 20,000 arrays. Strings, big integers and rationals
took the same path.

The capacity test is back. The same benchmark on 2.11.0:

| work (20,000 iterations) | outside | green main task | green child task |
|---|---|---|---|
| `int` | 8 ms | 8 ms | 7 ms |
| `float_new` | 8 ms | 9 ms | 8 ms |
| `float_same` | 7 ms | 8 ms | 7 ms |
| `round_float` | 7 ms | 7 ms | 7 ms |

`test/async.pl` now creates 20,000 floats in a green task and fails if it
takes over 5 s; the copy-every-entry path took over 7 s, and the fixed path
takes about 10 ms.

## A task's reads and caught errors are private (2.11.4)

CivV's Ask 4: `findall/3` copied every solution into the one shared store,
and `coco_throw` put a caught ball there too, so in a world of two or more
workers a read that wrote nothing the program could see paid the write
barrier. At two workers 200,000 findall solutions cost 1,463 ms and 2,000
caught raises 15 ms; at sixteen, 17,948 ms and 198 ms.

Each engine now has two private term stores, made on first use and freed
with the engine:

* `pst` holds `findall/3`'s solutions while the search's heap is wound back;
* `bst` holds a ball when a catch frame in that same engine will take it.

A private store's put skips the green barrier (`coco_store_put`), because
no other machine can see it. The table reclaimer marks both stores, so a
float or string that only a findall result or a private ball names is not
freed. A ball nothing in the engine catches is copied to the shared store
before the engine reports it, where an outer engine can read it.

The same benchmark on 2.11.4:

| 2,000 iterations | one worker | two workers | sixteen workers |
|---|---:|---:|---:|
| `findall`, 3 solutions | 3 ms | 3 ms | 3 ms |
| `findall`, 100 solutions | 55 ms | 56 ms | 67 ms |
| a caught undefined goal | 2 ms | 2 ms | 2 ms |

`test/async.pl` holds a two-worker ceiling over 200,000 solutions and 2,000
caught raises.

## A ball crossing a nested engine (2.11.6)

A catch outside a nested search is in the engine that started the search,
not in the search's own engine. `coco_throw` now looks at that immediate
outer engine: when it has a catch frame, the ball goes into the outer
engine's private `bst`, and the findall/`call_limited`/`with_output_to`
rethrow carries that store with the cell. Nothing writes the shared store.
`test/errors.pl` checks `statistics(store_used, _)` is unchanged around
`catch(findall(_, (member(X, [1,2]), throw(f(X))), _), E, true)`, and
around two thousand `catch(nb_getval(never_set_key, _), _, true)` misses.

A private store is reused between calls, but it does not keep its
high-water mark for ever: when its length returns to zero and its array is
larger than 65,536 cells, it frees the array and the next put allocates a
fresh one. A single huge findall therefore does not pin that memory to a
long-lived green task.

Each nested builtin still owns its own boundary semantics: a window records
a ball instead of letting an outer catch take it, and `with_output_to/2`
restores stdout before the outer throw. The ball's store is carried across
those boundaries rather than assumed to be the shared one.

## The review of 3.62.1

The green world was read end to end and each suspect path stressed. Sixteen
faults came out of it, every one of them in 3.62.0, every one with a
section of `test/async.pl` that is red there (22 checks of 66, one of them
in three runs of four) and an arm that takes the one rule back out. What a
program could see:

| what happened | how often, on four cores | the rule now | section |
|---|---|---|---|
| `async_run/1` never returned: a write published as the world ended counted workers that had left | 3 runs in 40 of one channel and one child; 8 in 8 of tasks that write for ever | a worker says it has left (`gone`) under the lock; a write counts only workers still in their loops | `world_end` |
| ... a task that never ends on the main's own worker | every run | the world ends when the main task ends | `world_end` |
| ... a task waiting inside `findall/3` when the world ended | 12 in 12 | the wait is abandoned, as a halt stops a task | `world_end` |
| a world died of a deadlock it did not have: more than 64 tasks waiting on one channel | every run | the lists hold the world's 1024 | `waiters` |
| `<bad-atom>`, a wrong float, a SIGSEGV: a task read what another stored before its own tables knew the names | every run of the shape | a sync after an acknowledgement made in a write's own wait, and of the main task's own machine after a foreign call | `names` |
| a write began under a task that had not stopped: a worker back from a foreign call acknowledged a write that never counted it | 20 in 20 | only a worker the write counted acknowledges it (`asked`) | `foreign_ack` |
| a deadlock for ever: a worker left for a foreign call with a second write unanswered, and the call waited for that writer (a `mutex_lock/1` of the mutex the writer holds) | 10 in 10 within 300 rounds | the worker answers every write published before it says it is away | `foreign_begin` |
| SIGSEGV: the atom table's bucket array freed under another worker's lock-free probe | 10 in 10 of 200,000 new atoms | not freed while the tables are shared, as no table's array is | `rehash` |
| SIGSEGV: a `library(thread)` thread beside a world took the world's names lock, and two worlds in two threads each other's | 4 in 4 | the lock and the generation are each thread's to know, a world's threads alone | `beside` |
| SIGSEGV: two waits inside `findall/3` stacked on one worker; the outer, answered, was run again by the inner | 3 in 3 | a served nested waiter is nobody else's to run | `stacked` |
| a false deadlock: a nested waiter that had its answer and had not woken read as dead to another | 12 in 30 | such a waiter counts as alive (`coco_g_live`) | `live_waiters` |
| a message handed to a task that was waiting for none: a nested wait that gave up stayed in its channel's list | 12 in 12 | it leaves the list | `gave_up` |
| `async_run/1` never returned: a dead world with a nested waiter in it; nobody woke the waiter | 3 in 4 | the deadlock check wakes it to look | `dead_nested` |
| `channel_send/2` that blocked: its status written into the task's last wait's cell, or the goal's first variable; a close under it read as sent | every run | the send leaves its cell, as `await` and a receive do | `send_status` |
| `halt/1` in a task: read as the task failing, and the program went on | every run | the halt is the process's | `halts` |
| a hang: a worker the system refused a thread for was counted, and tasks pinned to it | 3 in 3 under an address-space ceiling | the world is as wide as the threads it got | `narrow` |

And one with no failure seen: the workers were started, and the main task
made, with no lock (helgrind reports a race there on `async_run(true)`;
none with the lock held from the first thread to the main task).

**What it costs.** Nothing a count finds. The untraced engine is 3.62.0's
(`tools/flow/zero.sh`, work less padding: naive reverse 66 132 492
instructions to 66 132 531, queens 40 250 554 to 40 250 617, lookup
48 031 239 to 48 034 635), and so is a start (`cocolog query true`:
34 934 347 instructions less padding to 34 937 271). The first cut's start
was 103 171 instructions dearer, all of it in `coco_intern_len` and
`coco_functor_id`: every intern asks whether the names are shared, and the
lock, a word of the process through 3.62.0, had become a thread-local --
three instructions and two more saved registers where it was one, and a
call on Darwin. A count of the threads whose lock is set is asked first
now (`coco_tbl_live`, kept by `coco_tbl_set`; a worker clears its lock as
its thread ends), a word of the process again: 4 inside a world of four
workers and 0 after it, read with gdb.

**Not fixed, recorded.** `coco_functor_id` takes the names' lock and moves
the generation on every lookup, a hit too, where `coco_intern_len` has a
lock-free hit; and the world's end waits for a worker inside a long
foreign call. (The other two of this list as 3.62.1 left it -- a task's
making under an address-space ceiling, and a message written and read
with the world's lock held -- are the next section's. The functor lookup's
lock went in 3.64.3, and the socket, process and stream waits STATUS.md
recorded beside them were declared in 3.64.4, two sections on.)

## A world short of memory (3.62.3)

3.62.1's review left a task's making under an address-space ceiling
recorded and not done. Taken as one question -- what does a program see
when the allocator answers nothing? -- the answer through 3.62.2 was too
often something no program should see. With ONE allocation refused, each
allocation of five small worlds in turn (1,708 runs on 3.62.1), more than
one run in four did it: a SIGSEGV, a goal that `failed` though its clauses
were there, an `await` of a FAILED task that succeeded, `async_run/2` come
back with nothing bound, a variable written twice read back as two. Now a
program sees one of three things:

* **its answer**;
* **`error(resource_error(memory), _)`**, which a `catch/3` takes, from
  the builtin that could not be given what it asked for: `go/1,2` (the
  goal's text), `channel_send/2` (the message's), `channel/2` (the
  buffer), `await/1,2` of a task there was no memory to make, to run or
  to answer for, and `async_run/1,2` itself;
* **the end of its run**, `out of memory` and exit 2, where the HOST's own
  machine was refused memory outright.

**A task short of memory is one task's affair.** Its machine is finished,
the task ends with `resource_error(memory)` for its status, and whoever
awaits it raises that; the world, the one store and the other tasks go on.
A growth that was *given less than it asked for* is still the catchable
`resource_error(memory)` inside the task, as in any program since 1.10.28:
that is what one refused allocation comes to, and a task that catches it
goes on.

What was wrong, as a program met it:

| what happened | the rule now |
|---|---|
| an `await` of a task that had failed succeeded; `async_run/2` returned with nothing bound | a status is never nil, the nine that never change are literals nobody allocates, and library(async) refuses an unbound status by name (`error(system_error, _)`) |
| a status or a message read as another term, or as nothing: its text had been written, or read, across a refused allocation | such a text is no text: `resource_error(memory)` |
| SIGSEGV as a task was made | a task's machine has its first cells before it is anybody's, the reader's token buffer is there before a token is asked, and a write's record is the world's own |
| a channel whose buffer the allocator refused was used; one of a million million had the room its low 32 bits said | `channel/2` raises `resource_error(memory)` |
| an `await` of a task whose receive, send, await or yield was the last step of its quantum FAILED, and a world whose sender it was went dead (since 2.8.0): the quantum's stop came first, and the task's next run stopped on its stale block | a stop already asked for at a step is the stop: the block is the block, and no task ends on a channel's list |
| `async_run/1` of a dead world FAILED, or crashed, where it raises the deadlock (since 2.8.1): an idle worker finished the main task while that task's own worker was still inside its run | a blocked task whose worker has not come back is not counted dead; that worker asks again when it has |
| 60 bytes a round never freed: the answers a send and a closed receive give at once were copies | literals |

Under the world, in the engine, the same sweep found faults that are any
program's (STATUS.md has them): a machine marked out of memory went on
running, a term put into the store by halves, a variable copied as two,
`assertz/1` and a unification that FAILED for want of room, a text builtin
that answered for a text short of a piece. A machine refused memory
outright is finished and stops now, and a put, a read and a written text
are each all or nothing.

**A message is written once and read once** (the other item 3.62.1 left).
A send wrote its term twice and a receive read its message three times,
with the world's lock held; the text is written before the lock is taken
and read with the lock given back, and the receiver builds its answer
around the term it reads.

**How it is held.** `test/async.pl`'s six sections `ceiling`, `refusals`,
`channel_room`, `no_status`, `dead_running` and `quantum_block`: fixtures
run under rows of `ulimit -v` ceilings, and under `test/refuse.c`, a shim
before glibc's allocator that refuses the N-th allocation of a marked
stretch -- every allocation of a fixture in turn, one at a time, two in a
row, three and four (one refusal never refuses a growth of the machine's
arrays, the store's or a buffer: each asks again for less and is given
it; two is the growth refused outright, three a cell refused and then a
growth given short, four a text and the error named in its place both
refused their read). The fixtures are worlds on one worker and on two,
and runs of the HOST's own, which show what no world can: a task whose
machine was marked ends with `resource_error(memory)` whatever its engine
did after the mark, so an engine that ran on is seen only where the host
runs it. Every run must print its answer or `memory`, say the row's own
word, or end as a host out of memory ends. `quantum_block` walks a
receive, a send, a yield and an await across the last step of a
quantum: 2,412 worlds on one worker, every one answering.

## A wait that touches no store holds no write (3.64.4)

A write waits for every worker's acknowledgement, and a worker inside a C
call that waits on another party answers nothing until the call returns:
through 3.64.3 only library(thread)'s waits and raylib's `EndDrawing` said
so (2.10.1), and a task in any other wait held every `assertz/1` and every
first call's compile in the world for as long as it waited. Each of these
brackets its wait with `coco_g_foreign_begin` / `coco_g_foreign_end` now,
the term made and an error raised after the pair:

| the wait | where |
|---|---|
| `sleep/1` | lib/files.cicili |
| `tcp_accept/4`, `tcp_read/4` (the poll), `tcp_connect/2,3` (the look-up and the connects), `tcp_write/2` (a peer that reads nothing) | library(tcp) |
| `proc_run/4`, `proc_wait/3`, `proc_sleep/1` | library(process) |
| `thread_join/2` | library(thread) |
| `tls_accept/5`, `tls_connect/4`, `tls_read/4`, `tls_write/2` | library(tls) |
| a request's transfer | library(curl) |
| a read of a stream that may wait -- a pipe, a FIFO, a socket, a terminal, user_input among them -- and every open (a FIFO's waits for its other end) | library(stream), the reads through one macro, `st-away` |

Where the task that was to end the wait -- an accept, a close -- came back
from a foreign call of its own into the write still in flight, the world
stopped for ever: the waiter waited for the ender, the write for the
waiter, the ender for the write. `test/async.pl`'s `foreign_waits` holds a
kind a wait, each a child process with a ceiling: a waiter that says `go`
and waits a second and a half, a writer that times an `assertz/1` from the
word, and a task that ends the wait where somebody must. On 3.64.3 every
kind held the write 1.5 s, or 10 s for curl's timeout, or stopped the
world (a send ended by a close, a connect past a full backlog ended by an
accept). What a regular file's read pays is two tests of a slot's flag a
predicate. Since 3.92.0 a write that may wait is declared too: the
console's own writes and flushes, and library(stream)'s writes, flushes and
closes, where the descriptor is a pipe, a FIFO, a socket or a terminal -- a
megabyte into a pipe read 2.5 s late held the write two seconds through
3.91.1. Since 3.92.1 so is a load's own report to stderr, its ERROR and
Warning lines -- twelve thousand of them into a pipe read late held the
write some two and a half seconds on 3.92.0. Not declared: the tracer's
port lines and a load's not-together warning, said where the engine holds
what another worker's write could move, and a module's own stdio.

## What a finished `async_run` leaves in its host

Nothing runnable and nothing locked. By the time `async_run/1,2` returns it
has joined every worker thread -- each left its loop at a safe point, a
write in flight acknowledged and finished first -- unlinked the store's
machines, cleared `tshared`, freed every task's engine and machine and every
channel buffer, destroyed the world's mutexes and condition variables,
cleared `green_now`/`green_me`, and cleared this thread's shared-table
pointers with `coco_tbl_set(nil, nil)`. A task that had not ended when the
main task did is not run again: it stopped at the end of its quantum, or,
waiting inside a nested search, was stopped as a halt stops one -- no
`catch/3` takes it and no cleanup of its runs. The environment (including
`COCOLOG_GREEN_WORKERS`) is read, never written, by the runtime.

What deliberately remains is what the goal did to the one shared store: its
asserts and other writes are the caller's, as in any query, and name/code
tables may have grown. The shared tables grow without freeing the old array
(see the limits below), so a process that repeats `async_run` many times can
carry that memory even though no task does. The answer is copied into the
host's machine before the world is freed. A stall in *later* host work is
therefore not a green task or a held barrier that `async_run` intentionally
left; it needs a reduction that reaches it, because the runtime has no other
host state to leave.

## Limits, stated where a reader meets them

* A signal delivered to a green thread's machine writes that machine's
  engine cell; a blocking foreign call defers the signal until it returns.
* A task is preempted at a 10,000-step quantum; a foreign call holds its
  worker.
* The NAME TABLES are shared (2.8.1): one atom/functor/string/float/big/rat
  table for all workers, a world names mutex around the mutations and the
  alias list, lock-free value reads from the run-start sync. While shared,
  a table growth allocates a new array and never frees the old one -- one
  old array leaks per growth per world.
* ONE STORE (2.9.0): the caller's, for every worker and every task; a
  write is seen by all as soon as it lands, and it stops the world while
  it lands. A nested search inside a task -- `findall/3`, `call_limited/3`,
  `call_metered/4` -- is fenced by ITS limit and not by the quantum
  (2.9.4): a task's engine always carries `max_steps`, and narrowing used
  to read it as an outer step budget. **A nested search cannot carry a
  yield** (2.10.1): `await`, a blocking send/receive and a `yield` inside
  one wait in the builtin and run the worker's ready tasks, because the
  search's C stack is not part of the machine; `yield` there is a no-op.
  A consult or load a task runs and a module's own C state stay
  the worker's. No table reclamation or store compaction runs while a
  world does. A write waits for every worker to reach a safe point --
  except a worker that has declared itself inside a non-store foreign call
  with `coco_g_foreign_begin`/`_end` (2.10.1): its count is left out, and
  its return acknowledges and waits for any write still in flight before
  it reads the store. A call that touches the store must not declare itself
  this way, and a worker in an undeclared long foreign call still holds
  the barrier. Since 3.64.4 every wait the tree's modules make is declared
  (the section above lists them), and since 3.92.0 a write that may wait,
  to a pipe, a FIFO, a socket or a terminal. A write a task makes after the main task has ended is
  stopped for as any other is, by the workers still in their loops
  (3.62.1; through 3.62.0 it took no barrier, or one that counted workers
  already gone, and `async_run/1` could hang in its join); once
  `async_run/1,2` has returned no task writes. A task's FIRST call to a predicate the
  process has not read yet fetches it through the backend on the worker's
  thread; before 2.9.1 that crashed under `--embed` (the client kept one
  session, made on the host, and the engine's transaction is
  thread-local). The client keeps a session per thread now, and a thread
  that is not the connection's owner commits its own write in the
  store's hook, so a task may fetch and write under `--embed`; and against a
  server, where a thread that did not open the connection dials one of its
  own at its first use (4.3.0; through 4.2.1 all of them shared the one
  socket, and one transaction). A task whose write is refused, because
  another session was first, reads the predicate again by its next call.
  Each clause a task writes is committed as it is written; what it does by
  zigurat_call/2,3 or outbox_put/2,3 is committed as the task ends, and
  rolled back where it failed or raised. None of it is its host's, and what
  the host has changed and not committed is none of the task's, whichever
  worker runs it (4.4.0; through 4.3.0 the tasks of worker 0 wrote in the
  host's transaction, and those of one worker in one another's). A task that
  has called has a session of its own from then to its end, over a server a
  connection. Where one of its writes is refused, what it had called is
  rolled back with it, and `await/2` raises that it was. A FILE THAT A TASK
  CONSULTS is one write: the world stands still while it is read, but for the
  goals in it.
* SHORT OF MEMORY (3.62.3) a program sees its answer,
  `resource_error(memory)` or the end of its run, in what the sweeps reach:
  the world's own builtins, and the engine's puts, copies, unifications,
  reads and text builtins under them. Not swept, and not claimed: the
  engine's own start under a ceiling, and a builtin's scratch other than a
  text's. A write to the store whose text was refused fails and sends no row
  (3.64.6), and a load short of memory ends where it stands (3.63.2).
* 1024 tasks and 64 channels a world; a spawn copies nothing; a deadlock is
  the world's error. A world is as wide as the threads the system gave it
  (3.62.1): a worker refused its thread ends the count, and
  `async_workers/1` inside the world says what it got.
* THE WORLD ENDS WITH ITS MAIN TASK (3.62.1). What is still ready is not
  run, what is running stops at its quantum's end, and a worker inside a
  long foreign call is waited for: the join is as long as that call.
* A wait inside a nested search -- `await`, a blocking send or receive
  inside `findall/3` -- holds its worker's C stack. Two such waits stacked
  on ONE worker (the first waiter ran the second's task inline) can only
  return innermost first; when the outer one's answer is all that is left
  to come, the inner one raises `resource_error(deadlock)` in its task.
  Give such tasks a worker each, or wait outside the search.
* The world is M:N: the caller's thread and N-1 OS threads (N the online
  cores; `COCOLOG_GREEN_WORKERS` sets it; `async_workers/1` answers it),
  one store. A write waits for
  every worker, so a first touch that writes once an item is O(N) -- warm
  it on the host before `async_run/1` (bench/concurrency.pl's `store_warm`).
* A library predicate with a choice point per answer (`between/3`) is slow
  in a green store; the benchmark's work is a recursion (`bench/spin.pl`),
  and `test/async.pl` says so.
* A goal is read in the new machine's module; a module-qualified goal is
  not carried as one.

`cocolog 2.9.0`, the M:N world over ONE SHARED STORE: the caller's store
for every task, the pre-write barrier that stops the world for a write and
releases it after, the shared names table and the step quantum. Stage 4 -- the suite and the benchmark on this model -- is the
next rung. Reasoning stays 1.0.11.

# What is not done

As of cocolog 3.78.21 (`1f921d5`), 2026-11-26.

This file lists what STATUS.md's entries left NOT DONE and is still open.
Each item was checked against the entries after it and, where there was
doubt, against the binary and swipl 9.0.4. Each item names the entry it
comes from: "3.0.3" is the STATUS.md entry whose heading ends `(3.0.3)`, and
that entry has the detail.

## Gaps against swipl

- **Postfix operators** (3.2.0). `op(200, xf, ff)` raises
  `domain_error(operator_specifier, xf)`. swipl accepts `xf` and `yf`, and
  reads `a ff` as `ff(a)`. Work on this began on 2026-11-26 and was paused
  before any code changed. The section "Postfix operators: notes from the
  paused work", below, has what it found and the plan.
- **Dicts** (3.2.0). `_{a:1}` is a syntax error (`operator_expected`).
  swipl reads it as a dict, and has the `.` operator that dicts use.
- **`thread_initialization/1`** (3.2.0; COMPAT.md has the row). It runs its
  goal now and never again. swipl runs it again at the start of every
  thread created after it.
- **`thread_create/3`**, found while checking the item above.
  library(thread) has only `thread_create/2`, so a call of
  `thread_create/3` raises an unknown-procedure error.
- **Including a library cocolog compiles in** (3.5.0, 3.13.1; COMPAT.md has
  the row). `:- include(library(lists))` raises
  `existence_error(source_sink, library(lists))`. swipl reads the
  library's source, whose `module/2` makes the rest of the including file
  that module's. library(flow/chart) and cocolint read nothing for it
  either.
- **The suggestions after an unknown procedure** (3.3.0):
  - The REPL never corrects a goal. swipl's toplevel asks
    `Correct to: "foo(x)"?` when exactly one name is near.
  - A library predicate is suggested only where swipl's system module has
    it. swipl also suggests one after its autoload has loaded it.
  - Predicates of a loadable module (a `.so`) are never suggested, nor
    predicates a remote store holds that this process has not read.
  - A name past ASCII is compared byte by byte, where swipl compares
    characters. This one has not been re-checked since 3.3.0.
- **An embedding library: `libcocolog` with `cocolog.h`** (the owner's ask,
  2026-11-29). There is no library a C program can link to call cocolog,
  and no header. swipl ships libswipl and `SWI-Prolog.h`, where
  `PL_open_query()` and `PL_next_solution()` hand a C program a goal's
  answers one at a time. The engine already works that way inside, as
  `test/state.cicili` drives it:
  - `coco_machine_init`, `coco_store_init` and `coco_engine_init` make a
    machine, a store and an engine.
  - `coco_consult` reads program text into the store.
  - `coco_read_goal` and `coco_engine_ask` read and ask a goal.
  - `coco_engine_next` computes the next answer only when called: 1 an
    answer, 0 no more, -1 an error.
  - `coco_freeze` and `coco_thaw` save the machine as text and resume it.

  What packaging needs:
  - A header of opaque handles, and a library built by clang in release
    mode like every binary here: open, consult, ask, next with the answer
    as text, freeze, thaw, close. The `coco_*` names stay internal, and the
    header is the stable surface.
  - An open that does what `cocolog.cicili`'s setup does: it registers the
    compiled-in modules and preloads the libraries. The test binaries carry
    only the core engine, with no `format/2`.
  - A call that runs at most N inferences and returns. A stop at
    `max_steps` answers -1 with "inference limit reached", and
    `coco_limit_go` notes that resuming directly after that stop restarts
    the clause. No test resumes in place. The tested resume is
    `coco_freeze` then `coco_thaw`, as `cocolog step` does across
    processes. The green scheduler resumes in place through its quantum
    (`greenq`, `gstop`), and the call could use that path.

  Until then a coprocess works. A C program writes a goal to `cocolog -s`
  over a pipe and asks for each answer in turn. Between asks the search
  waits in `read_term/3` and uses no CPU. Each answer took about 33 µs on
  the four-vCPU Linux box (2026-11-29).

## cocolog's own limits

- **A module's file read again** (2.14.0):
  - Rows an earlier process's consult wrote, for a predicate the new text no
    longer defines, stay if this process has not read that predicate. The
    drop walks only the predicates this process holds.
  - A library(thread) thread's store keeps the module as that thread loaded
    it. A re-read changes only the store that does the reading.
  - The module registry keeps every text it ever held, one more for each
    re-read. This is a stated leak.
- **The embedded store** (3.0.3):
  - A store whose hexmap (its page map) was emptied opens as an empty store
    and says nothing. The engine frees any page its hexmap does not cover,
    and that state cannot be told apart from a first commit that was killed
    before its hexmap was written.
  - `sequence has no memory to read` is not counted as damage.
  - A process that holds a store, runs a second cocolog over the same store
    and waits for it, waits forever: the child waits for the parent's lock.
    Nothing in the tree does this.
  - Each library(flow/debug) window over `embed(Dir)` gives its child a copy
    of the store, so with `windows=N` every window running at once holds a
    copy of the store's size on disk.
- **Deep expressions** (3.61.0). Past an expression's 101st compound, the
  evaluator walks the whole expression to ask whether it is cyclic. Only a
  raise, or a run that never ends, distinguishes a cyclic expression
  without that walk. Asking only at that point would need every raise in
  the evaluator behind one test, and a count in the walk that evaluates
  deep expressions.
- **ZiguratIP under refused memory** (3.62.7):
  - A fresh page whose entry is refused leaks until the store's next open.
  - A B-tree map that a refusal stops part way is rolled back as any staged
    row is. The sweep tests this for the indexes cocolog's writes reach;
    nothing tests it for a split of a root.
  - The sweep's fixtures never reach a log merge. The frees after a commit's
    intention are checked by reading the code, and by `rr_tail` for the free
    list alone.
  - A growth given less than it asked for stops the engine at its next
    step. So an assert whose row was already written can raise afterwards.
- **`vacuum_kb/0,1`** (3.63.1). It still flushes the host's dirty list
  before its pass (`coco_zg_vacuum` in lib/zigurat-kb.cicili). A green task
  that then changes a predicate the turn changed, by anything but an
  append (a retract, an `asserta`), can wait on it, as every task did
  through 3.63.0.
- **A write to a pipe whose reader falls behind** (3.64.4). library(stream)'s
  writes and the console's own output wait once the pipe's buffer fills,
  and are not declared foreign calls. In a green world the waiting task
  holds up every write meanwhile.
- **valgrind with a small `--main-stacksize`** (3.78.10). Below
  min(RLIMIT_STACK, 16 MB), the first thread's stack reserve still runs past
  the stack valgrind made, because the program cannot ask valgrind its size.
  Such a run needs a `ulimit -s` no larger than the stack it gives valgrind.
- **Sweeping dead clauses in a green world** (3.78.21):
  - A world holds one question at a time. A sweep attempt for another
    predicate is turned down while one is owed, even though nothing may
    hold a frame on it.
  - A task running a long nested search keeps a question owed for the whole
    search, and every sweep attempt in the world is turned down meanwhile.
    The write barrier used before would have waited just as long.
  - A loop over five or more predicates with dead clauses writes a charge
    slot back at each change of predicate.
  - Restoring `tback` and the probe's doubling of it are stores with no
    lock. A lost store only delays the next attempt by one doubling.
- **What a query's pieces cannot do apart** (3.79.0: `cocolog split`,
  `work --split`, STATUS.md's entry). A split shares one query's search
  between machines, and these are the parts of the problem left open:
  - **One snapshot for all the pieces, without a copy.** Each turn is one
    transaction and reads the knowledge base as committed when the turn
    begins. The pieces of a query take their turns at different times, so
    in a knowledge base others write, a write committed between two turns
    is seen by one piece and not by another. Since 3.80.0
    library(distribute) gives a query a knowledge base of its own, a copy
    taken in one SNAPSHOT transaction (`cocolog copy`), so every piece
    reads one snapshot -- at the copy's cost, 0.5 to 0.9 s for 20 000
    clauses over the server. Pinning a query to the snapshot it started at
    with no copy needs ZiguratIP: a transaction takes its snapshot stamp
    when the one before it ends (`transaction_reset`'s `init_time` in
    MVCCS-cicili), and no call sets an earlier one. The versions such a
    snapshot would read are kept until a vacuum. The change would be a
    transaction that begins at a stamp the client names, refused when a
    vacuum has passed that stamp; the query would record its stamp at
    `start`.
  - **A query's own writes, seen by its other pieces in commit order.** In
    its snapshot a query's asserts and retracts land in the copy, and a
    piece sees another's once that piece's turn commits: commit order, not
    Prolog's. They are never written back to the knowledge base the copy
    was taken from.
  - **Side effects in Prolog's order.** A piece's asserts, retracts and
    output happen when its turn runs and commit with its turn. A sequential
    run would order them by the search. Aurora and Muse hold a branch's
    side effects back until the branch is leftmost. cocolog does not, so a
    query whose answers depend on what other parts of its search wrote
    should not be split.
  - **Choice points a pending cut, catch or cleanup can reach.** A split
    refuses them: the taker's work could be pruned by the cut, or unwound
    by a throw, in a sequential run. The leftmost rule would split them
    anyway and treat the taker's work as speculative until the cut is
    passed or the catch is left. So a search inside an if-then-else's
    condition, or under catch/3 or setup_call_cleanup/3, is not split.
  - **Speculative work is not stopped.** After the first error in Prolog's
    order, the pieces past it run on to their end. `cocolog answers` does
    not say what they find, but they spend the turns.
  - **Most choice points' alternatives are given away whole.** A split
    divides between/3's and member/2's remaining alternatives between two
    pieces, half each (`coco_split_divide`). Any other choice point goes to
    one piece whole: the remaining clauses of a fact table, nth0/3 and
    nth1/3 enumerating, select/3, append/3 splitting a list, a program's own
    recursive generator. Over such a choice point the pieces form a chain,
    each split leaving the keeper its current alternative and the taker
    all the rest, so a piece starts one alternative after the one before
    it. Measured on between/3 before the halves, three workers ran twelve
    costly answers 1.7 to 1.8 times as fast as three taking turns, where
    the halves run them 2.0 to 2.4 times as fast. A clause frame's
    remaining clauses could be divided by changing its `clause_ix` and
    `cend`, once the selection's walk under an index is followed to the
    middle candidate.
  - **A piece another host's dead worker held waits for its note to go
    stale.** A pool worker's saves note the machine as its own (`by:`,
    stale after 60 s), and a split notes a piece as the hungry worker's
    (`for:`, stale after 5 s). Since 3.82.0 a note names its worker's
    incarnation, and a worker whose process is gone is passed over at once
    -- on an embedded store every worker but this process's is gone. Over a
    server, a worker on another host cannot be asked after, and its notes,
    and any note from before 3.82.0, are still waited out.
  - **No AND-parallelism.** The goals of a conjunction run in order in one
    machine. Running independent goals apart would need them to share no
    unbound variable at run time, and their answers combined.
  - **A hungry row of another host's dead worker stays** in
    `cocolog::hungry`. Since 3.82.0 a row names its worker's incarnation:
    busy workers pass over the row of a process that is gone, and `cocolog
    reap` takes it away. Over a server a worker on another host cannot be
    asked after, so busy workers split for its row until one of them takes
    it, or `cocolog reap all` clears it.
- **What a replica cannot do** (3.81.0: `cocolog dump` and `cocolog
  restore`, library(replicate); 3.82.0: the standby, `cocolog delta`;
  STATUS.md's entries).
  - **A server has no synchronous standby.** An embedded store keeps one
    (3.82.0: `cocolog --embed P replicate HOST:PORT`, every commit held by
    the standby before it is made), but a server's store is ZiguratIP's,
    and a commit that returns only once a second server holds it belongs in
    ZiguratIP's commit path, which cocolog does not change. Following a
    server is library(replicate)'s sync: above the store, asynchronous, the
    replica as old as its last sync. What the primary committed after that
    is lost with the primary -- not a query's answers, which the replica's
    pool finds again, but a program's own writes, which nothing does again.
  - **The standby's wire is unauthenticated and in the clear.** Whoever
    reaches its port can greet it, and a standby that follows no store yet
    takes the first primary's store whole. Pin it to a store
    (`standby PORT STORE`), and keep the port to a trusted network.
  - **One standby, and no commit without it.** A primary ships to one
    standby; a chain or several are not built. The replication is strict:
    a primary whose standby does not answer commits nothing, which keeps the
    two one state and fences an old primary after `promote`, and stops the
    primary's every commit while its standby is down. There is no mode that
    commits alone and catches the standby up later.
  - **A standby is one process's.** It holds its store as any process
    holds an embedded store: nothing reads the standby's store while it
    serves, and it serves one primary's connection at a time -- one that
    says nothing for half the standby's wait (`COCOLOG_STANDBY_WAIT`/2, 30
    s) is dropped, so a primary whose host died holds it that long at
    most, and a primary after it waits that long for its greeting.
  - **A sync still reads everything, every time.** Since 3.82.0 a follow's
    round restores a delta -- the units that changed, each whole -- over
    the base it kept from its last round. But the delta is made by dumping
    the primary's knowledge base whole, so a round still READS the
    knowledge base's size, and a machine of a hundred chunks whose turn
    changed one is carried whole. Reading only what changed would need the
    store's own versions.
  - **No failover decision.** Nothing decides that the primary is gone,
    fences it off, or points the workers at the replica: the caller does --
    `promote` is a command, and a strict standby's primary fences itself
    only because it can commit nothing. Two stores both taken for the
    primary would each run the same machines, and their answers together
    would not be one run's.
  - **An embedded primary cannot be followed by a sync while a pool works
    it.** An embedded store is one process's at a time, so a dump waits for
    the pool to end. Its standby keeps it in step meanwhile.
  - **Neither the hungry workers' rows nor a machine's claim is carried**
    by a sync. A replica's pool starts with none, as it should: the
    primary's workers are nobody there. (A standby holds the store as its
    primary does, rows and notes too; a promoted one's pool passes over
    the old primary's workers, which are gone.)
- **What the outbox cannot do** (3.82.0, library(outbox)).
  - **Exactly once.** A dispatcher marks a row done after its effect, and
    one that dies in between leaves the effect to be made again: delivery
    is at least once, and the receiver dedupes by the row's key.
  - **A key checked at READ COMMITTED.** Two transactions that put one key
    at once, neither committed, both write it; the receiver's dedupe by key
    absorbs the second.
  - **A claim another host's dispatcher holds waits out its lease** (60 s,
    `lease(Secs)`): that dispatcher's process cannot be asked after from
    here.

## Kept on purpose

These are choices, not oversights. Each is stated in the STATUS.md entry
named, and most have a row in COMPAT.md.

- Modules are one namespace (3.4.0, 3.6.0). `use_module/1` of a file with no
  `module/2` loads it, where swipl refuses it. Two modules may define one
  name. A module's import list is not read.
- A store made after a module's read failed passes that module by. swipl's
  thread sees what the module defined before the error (3.6.0).
- `[123]` names the file `{`, because a list of codes is one name. swipl's
  is a list of one file, `'123'` (3.4.0).
- A directory reached through a link is named by the path given. swipl
  names it by the first path it met it through (3.4.0).
- An include of a file already open on the way down to it, or 64 files
  deep, is refused. swipl reads it again forever (3.5.0).
- A variable in a report is written `_G` and a heap position. swipl writes
  `_` and a number (3.4.0).

## Not re-checked

- When a directory is named as the `-s` script, the message keeps the
  comment `(is a directory)`. swipl's include prints that comment and its
  script load does not (3.5.0).
- The guard in `lb_mod_unloaded` for a module compiled in or loaded from a
  `.so` has no case in the tree that reaches it, because every `.so` here
  has clauses in its Prolog half (3.6.0).

## Closed since

These were NOT DONE in an earlier entry and have been done since. They are
listed so that nobody looks for them again.

- `print_message/2` and `sumlist/2` (2.16.0).
- A worker's answers after its turn's commit, found by a kill test on
  2026-11-30 (3.79.0): each answer is a row of the turn's own transaction,
  `cocolog answers NAME` reads them from the store, and a worker flushes
  its output after each turn.
- `term_to_atom/2` of a text with more after its term (`'1.0 x'`) raises
  swipl's `syntax_error(operator_expected)` with swipl's
  `string("1.0 x . ", 3)` (since 3.10.0). Checked on 3.78.21.
- swipl's declaration operators, `table`, `thread_local`, `volatile`,
  `module_transparent` and `public` at 1150 fx (3.2.0).
- The `However, there are definitions for:` lines after an unknown
  procedure (3.3.0).
- A load's relative path looked for beside the loading file first; swipl's
  `Dir/File` specs, its existence errors, and absolute paths in messages
  (3.4.0).
- `include/1` (3.5.0), and an include of a list of codes (3.13.1).
- An error that ends a nested load is reported at its directive (3.6.0).
- A nested file's `initialization(G, main)` runs after the whole load
  (3.7.0).
- `sleep/1` (3.8.0) and `writeln/2` (3.9.0).
- A syntax error's id, term, place and message (3.10.0, 3.11.0).
- Grammar rules and `dcg_translate_rule/2` (3.13.0), and `expand_term/2`
  with the expansion hooks (3.14.0).
- A quoted operator, the spaces around it, and `term_to_atom/2`'s control
  characters (3.15.1).
- library(stream)'s errors (3.16.0).
- A load's singleton and not-together warnings (3.17.0), including clauses
  split by an include (checked on 3.78.21), and the compiler's warnings
  (3.19.1, 3.19.5).
- The layout of `listing/1` and `portray_clause/1` (3.18.0).
- A retract whose write-through the store refuses now raises (3.64.7).
- The note in 3.62.5 about `$` guards was a misreading, corrected in 3.62.7:
  `a :- $, p(_)` over two clauses of p/1 raises
  `determinism_error(p/1, det, nondet, guard_in_caller)` in both systems.
- Two stale lines in CLAUDE.md, corrected on 2026-11-26:
  - The bullet "A float is written as SWI 9 writes it" said `term_to_atom/2`
    reads the first term of its text and ignores the rest.
  - The bullet on dispatch said a load takes the clauses of one name that
    are not together in a file without a word.

## Postfix operators: notes from the paused work

Work on postfix operators began on 2026-11-26. At the owner's word, it was
paused before any code changed. These notes record what that work found, so
that it can start again from here.

Every answer below is swipl 9.0.4's own. Its source explains them:
`pl-read.c`'s `complex_term()`, `pl-write.c` and `pl-op.c`.

The examples use these declarations:

```prolog
:- op(200, xf, ff).   :- op(200, yf, gg).   :- op(300, xf, tf).
:- op(500, xf, fv).   :- op(800, xf, hi).   :- op(1100, xf, hh).
:- op(500, yfx, ip).  :- op(200, xf, ip).   % ip is infix and postfix
:- op(200, fy, pq).   :- op(200, xf, pq).   % pq is prefix and postfix
:- op(200, fx, gx).
```

### op/3 and current_op/3

- `op/3` takes `xf` and `yf`.
- One name may be a prefix, an infix and a postfix operator at once. swipl
  does not apply ISO's rule against an infix and a postfix operator of one
  name.
- `op(P, xf, ',')` raises `permission_error(modify, operator, ',')`.
  `op(P, xf, '|')` raises `permission_error(create, operator, '|')` at any
  priority. `[]`, `'[]'` and `{}` are accepted.
- `op(0, xf, ff)` removes the operator. A second `op/3` of the same kind
  replaces it.
- `current_op/3` lists a name's kinds in the order prefix, infix, postfix:
  `ip` gives `500 yfx` and then `200 xf`.
- swipl declares no postfix operators of its own.

### Reading

swipl's reader keeps a stack of operators and a stack of operands. cocolog's
reader has worked the same way since 3.62.0.

After an operand, a name is taken as an infix operator if it is one, and as
a postfix operator only otherwise. A postfix operator then does three
things:

1. It reduces the operators before it that its left side admits, as an
   infix operator would.
2. It is applied at once if both of these hold:
   - its priority is no more than the right priority of the operator before
     it (1201 if there is none, or if that operator is postfix);
   - its operand fits.
3. Otherwise it waits on the stack, and takes whatever term is built above
   it later.

Where no operator is before it (1201) and its operand does not fit, the
clash is reported at once, at the postfix operator. In every other case it
is reported where the term ends.

| text | swipl |
|---|---|
| `a ff` | `ff(a)` |
| `a gg gg` | `gg(gg(a))` |
| `a ff ff` | operator_clash at the second `ff` |
| `a ff ff b` | operator_clash at the second `ff`, at once |
| `x = a ff ff b` | operator_expected at `b` (the clash would come at the end) |
| `a ff gg` / `a gg ff` | `gg(ff(a))` / operator_clash |
| `- a ff` / `- a gg` / `- a tf` | `-(ff(a))` / `gg(-(a))` / `tf(-(a))` |
| `x = a ff` / `x = a hi` | `x = ff(a)` / `hi(x = a)` |
| `a, b hh` / `a hh, b` | `hh((a, b))` / operator_clash at the `,` |
| `x - a fv` | operator_clash at the end of the `-` |
| `gx a ff` | operator_clash at the end of `gx` |
| `a ff b` / `a ff(b)` | operator_expected |
| `f(a ff)`, `[a ff\|T]`, `{a ff}` | the postfix term inside |

A prefix operator followed by a postfix operator becomes its atom when the
postfix operator's left priority is more than the prefix operator's right
priority. So `- tf` reads `tf(-)`, but `- ff` reads `-(ff)`.

An infix operator that is also postfix, waiting for its right operand,
becomes postfix in three cases (swipl's `modify_op()`):

- the term ends there;
- an infix operator follows whose left priority is more than the waiting
  operator's right priority;
- a postfix operator follows under the same test.

When it becomes postfix it is applied to its left operand with no priority
check. A prefix operator after it is read as prefix first.

| text | swipl |
|---|---|
| `a ip` | `ip(a)` |
| `a ip ip` | `ip(ip(a))`, although `ip` is `xf` 200 |
| `a ip = b` / `a ip, b` | `ip(a) = b` / `(ip(a), b)` |
| `a ip hi` | `hi(ip(a))` |
| `a ip ff` / `a ip - b` | `ip(a, ff)` / `ip(a, -(b))` |
| `a ip \| b` | quoted_punctuation |

A postfix operator's clash is placed at its start. An infix operator whose
left operand is too big (a postfix term) has its clash placed at the infix
operator's start: `a hi = b` reports operator_clash at the `=`.

A postfix term's position is
`term_position(ArgFrom, OpTo, OpFrom, OpTo, [ArgPos])`. For example,
`a ff + b gg` gives
`term_position(0,11,5,6,[term_position(0,4,2,4,[0-1]),term_position(7,11,9,11,[7-8])])`.

### Writing

A compound of one argument is written prefix if its name is a prefix
operator, so prefix wins over postfix. Otherwise it is written postfix if
its name is a postfix operator:

- the operand comes first, at the operator's priority less one (`xf`) or at
  its priority (`yf`);
- the name follows;
- the whole is bracketed where its priority is more than the context
  allows.

An atom that is an operator of any kind, postfix included, is bracketed
where it stands as an operator's operand.

| term | `writeq/1` |
|---|---|
| `ff(a)`, `gg(gg(a))`, `ff(1)`, `ff(-1)` | `a ff`, `a gg gg`, `1 ff`, `-1 ff` |
| `ff(ff(a))`, `ff(-(a))`, `ff(-(1))` | `(a ff)ff`, `(-a)ff`, `(- 1)ff` |
| `ff(ff)`, `ff+a`, `-(ff)` | `(ff)ff`, `(ff)+a`, `- (ff)` |
| `-(ff(a))`, `hi(a=b)`, `hi(a)=b` | `-a ff`, `a=b hi`, `(a hi)=b` |
| `ff("s")`, `ff([])`, `ff(f(x))` | `"s"ff`, `[]ff`, `f(x)ff` |
| `'++'(a)`, `'++'('++'(a))` | `a++`, `(a++)++` |

`write_canonical/1` and `ignore_ops(true)` write `ff(a)`. In a clause body,
`portray_clause/1` writes `a ff`.

### The plan for cocolog (not built)

- **op/3:**
  - Postfix operators go in the table a program adds to, as kind 2. There
    are no built-in ones.
  - `xf` and `yf` are added to `*op-types*` and `coco_op_type_of`.
  - A count of the declared postfix operators is kept. Every new check in
    the reader and the writer asks it first, so a program that declares none
    takes exactly the paths it takes now.
- **The reader:** the loop in `coco-parse-term-body` keeps its present
  path, and the new work goes in four places.
  - *A postfix operator after an operand.* It is read in a cold block that
    has its own loop over the tokens after it. A postfix operator that
    waits gets a frame of a new kind, a unary one whose operand is the
    frame's term. After a postfix term, an infix operator must ask whether
    its left operand fits. Where it does not, the frame never reduces, and
    its clash is said at the operator's start when the term ends.
  - *An infix operator that is also postfix.* At its push, behind the
    count, the token after it is asked whether `modify_op()` would make the
    operator postfix.
  - *A prefix operator before a postfix operator.* This is handled in
    `coco_starts_term` and `coco_term_px_atom`.
  - *Errors and positions.* `coco_term_misfit` places a clash by the
    frame's kind, `coco_term_pending` takes the two new kinds, and a
    `coco_pos_postfix` builds the position.
- **The writer:** a postfix branch after the prefix one. Bracketing an atom
  that is only a postfix operator also asks the count.
- **Everything else that knows the operator kinds:**
  - `current_op/3`'s `'$ops'/4`;
  - the operators a frozen machine keeps (`lib/state.cicili`);
  - any table that lists operator types.
- **The case:** `test/files/postfix.pl`, run by both systems under the files
  case, built like `test/files/op_reduce.pl`.
- **What to watch:** the cost of a start and of a consult. 3.62.0's notes
  in STATUS.md record how a small change in that loop moved its registers.

# What is not done

As of cocolog 4.2.0, 2026-12-23.

This file lists what STATUS.md's entries left NOT DONE and is still open.
Each item was checked against the entries after it and, where there was
doubt, against the binary and swipl 9.0.4. Each item names the entry it
comes from: "3.0.3" is the STATUS.md entry whose heading ends `(3.0.3)`, and
that entry has the detail.

## Gaps against swipl

- **Dicts** (3.2.0). `_{a:1}` is a syntax error (`operator_expected`).
  swipl reads it as a dict, and has the `.` operator that dicts use.
- **Including a library cocolog compiles in** (3.5.0, 3.13.1; COMPAT.md has
  the row). `:- include(library(lists))` raises
  `existence_error(source_sink, library(lists))`. swipl reads the
  library's source, whose `module/2` makes the rest of the including file
  that module's. library(flow/chart) and cocolint read nothing for it
  either.
- **The suggestions after an unknown procedure** (3.3.0):
  - A library predicate whose FIRST call was a library's own is not
    imported by the program's later call (3.91.0), so it is not suggested
    and current_predicate/1 does not name it: the step asks once a functor,
    and the later call takes what the first left. The member/2 that
    library(print_message) calls to write an unknown procedure's near names
    is one. Asking at every call would put a question in the step's fast
    path. Also not swipl's: the engine's own C rows of a library
    (listing/1, portray_clause/1) import nothing.
  - Predicates a remote store holds that this process has not read are
    never suggested (3.89.0).
- **`exists_source/1`** (4.0.0). `:- if(exists_source(library(X)))` is the
  condition swipl programs write most, and cocolog has no such predicate, so
  the load says `Unknown procedure: exists_source/1` and takes the else.
- **A module file's own `append/3`** (4.0.0). swipl keeps a predicate a file
  with `module/2` defines to that module. cocolog has one namespace, so a
  definition of a library's name in such a file is what every file of the
  program calls; the libraries keep their own. cocolint's N5 names each one.
  And a module file of the program's that imports library(lists) calls the
  program's `append/3` where another of its files defines one, where swipl's
  calls lists'. Keeping it to the module needs the module of every call: the
  clause's own is known, but not that of a goal a findall/3 or a maplist/3
  runs for it, and a knowledge base's rows do not say it.
- **A goal a library builds as it runs of a name the program defined**
  (4.0.0). A library's clauses call their own `member/2` where the program
  has one, because each written call is renamed as the program takes the name.
  A goal made with `=..` or handed in as data is not, and calls the
  program's. In the tree only library(yall) builds goals of a public name,
  its own `>>` and `/`, so a program that defines `>>/3` for itself takes
  them from its lambdas. The same holds of a call a library's clause has
  still to make when a goal it runs for the program asserts the program's
  first clause of the name.
- **A C predicate's name the program took, over HTTP, before the first
  fetch** (4.0.0). The names come with the first answer, so
  `cocolog --http query "last([1,2],X)"` over a program's own last/2 runs the
  engine's, as through 3.93.3, where any call of a predicate before it makes
  it the program's. Asking first would cost every such process a request.
- **`current_predicate/1` of a predicate the knowledge base holds and the
  process has not read** (found 4.0.0; 3.93.3 answers the same). It says no
  until a call, clause/2 or listing/1 reads the predicate. Saying yes would
  need care: a file that defines a helper under
  `:- if(\+ current_predicate(helper/1))` is consulted by every process that
  runs it, and would define it in one run, skip it in the next, and lose it
  from the knowledge base there.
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

- **What the knowledge base keeps of a program's files** (4.0.0):
  - A store written before 4.0.0 holds no record of which predicates each
    file defined, so the first consult of a file that has dropped one leaves
    that one's old rows. Consult the file as it was once, or `cocolog forget
    NAME ARITY`.
  - A running server does not see a library's name that another process's
    consult takes after it started. library(httpd)'s pool asks the knowledge
    base for the names, and for rows under a library's names, once a process,
    so its pages go on calling the library's until it is started again, as
    through 3.93.3.
- **A module's file read again** (2.14.0):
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
    copy of the store's size on disk. The copy ships its commits to nobody
    (4.2.0). A copy made by hand of a store that replicates does, to the
    original's standby: delete `replica` from it first.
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
- **What a machine's stop may still take** (4.1.0). A store has a journal since
  4.1.0 and is as it was at the last commit. Not covered: a disk that says it has
  synced when it has not, a block the disk itself loses, a store opened with
  `ZIGURATIP_JOURNAL=0`, and on macOS the last commits before the stop, whose
  sync there is a barrier: the store is whole, as it was some moments before.
- **Two rows of one key that a release before 4.0.4 let in** are two rows still
  (4.1.1). `cocolog vacuum` counts them and `cocolog list` names the machines,
  and nothing chooses between them: which one is right is not in the store.
  `cocolog drop NAME` drops one, and leaves the query's pieces to the other.
- **The outbox's key is not UNIQUE** (3.82.0): two transactions that put one key
  at one moment both write it, in this release too. The vacuum does not count
  them, and `cocolog outbox` lists both.
- **What two sessions both ADD is there twice** (4.3.0). A commit is refused where
  another session took a clause this one takes. Nothing is refused for a clause
  that is not there: two sessions that each look for `seen(x)`, find none and
  assert it leave two, and so do two processes that consult one file for the
  first time at the same moment (each finds the other's clauses only once they
  are committed). There is no key to say that a fact is to be
  there once. Where that matters, take a fact that is there -- `retract(turn(N))`,
  then `assertz(turn(N1))` beside the rest -- and the second is refused.
- **A session reads a predicate once** and does not see what others commit to it
  afterwards, until a turn of its own that changed it is rolled back: a thread's
  run and a pool's request read it anew each time. What it writes is right all
  the same: it touches no row it has not read, and what it adds with assertz/1
  or asserta/1 goes past what others have added. A clause put BETWEEN two, as a
  file read again puts one, goes between the two it read.
- **Every N-th green task writes in its host's transaction** (2.9.1): the tasks
  of worker 0 run on the host's thread, and a session is a thread's. What such a
  task writes is committed with the host's next commit, where any other task's is
  committed as it is written, and which of them it is depends on the number of
  workers. A program whose tasks write is to commit after async_run/1.
- **A green task's consult is written a clause at a time** (4.3.0): a task has no
  transaction, so each clause of the file is taken and given again in its own, and
  another session that retracts one meanwhile is refused where the text has not
  changed. Consult before async_run/1, or in a thread.
- **abolish/1 and a clause another session adds** (4.3.0): it takes the clauses
  this session read and withdraws the declaration. What others have added since
  stays, and is a predicate again for whoever reads it.
- **What a file's load changed is no part of the turn** (4.2.1): a program that
  consults a file and rolls back has the file's clauses still, and they come to
  the store with its next commit. So do flags and nb_setval/2's globals stay,
  and what a goal asserts inside with_local_clauses/1.
- **`vacuum_kb/0,1`** (3.63.1). It still flushes the host's dirty list
  before its pass (`coco_zg_vacuum` in lib/zigurat-kb.cicili). A green task
  that then changes a predicate the turn changed, by anything but an
  append (a retract, an `asserta`), can wait on it, as every task did
  through 3.63.0.
- **A report to stderr said from inside the engine's work** (3.92.1,
  3.92.2, 3.92.3, 3.92.4). A load's ERROR and Warning lines, its not-together
  warning, the tracer's port lines, and a Zeytun warm's and tensor row's
  request and failure line are declared foreign calls where
  they may wait, but one write to stderr is not, and in a green world a
  task whose such line waits on a full pipe holds up every write:
  - Zeytun's fetch failure line. A predicate's fetch runs under the
    store's write barrier (`coco_pred_ensure`), where a declared call is
    none (`coco_g_out_away` answers 0 inside a write), and its HTTP
    request holds every other worker for as long as it takes, the line
    with it. Freeing the world for the request would need the fetch to
    read before the barrier and store after it.

  A module's own stdio is not declared either.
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
  - **AND-parallelism is opt-in and strict (3.93.0).** library(andpar)'s
    `A & B` runs B as a green task only when A and B share no unbound
    variable at the call; a plain `,` still runs in order, nothing finds
    independence by itself, and B's answers are all collected (a B with
    infinitely many never joins).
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
  `module/2` loads it, where swipl refuses it. Two modules that define one
  name define one predicate. An import list says only whether a definition of
  the program's of a library's name is refused (4.0.0).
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

- The guard in `lb_mod_unloaded` for a module compiled in or loaded from a
  `.so` has no case in the tree that reaches it, because every `.so` here
  has clauses in its Prolog half (3.6.0).

## Closed since

These were NOT DONE in an earlier entry and have been done since. They are
listed so that nobody looks for them again.

- A program's definition of a library's name is the program's alone, in every
  process over a knowledge base; a string is a string across the store, a
  channel, a thread and a green task; a file read again drops from the
  knowledge base what it no longer defines, whether or not this process had
  read it; `:- if(G)` and `:- elif(G)` run any goal; a call qualified
  `lists:append(...)` imports nothing, and one from a module/2 file refuses
  no definition of user's (4.0.0).

- A suspended machine keeps its strings, and its integers past 60 bits and
  its rationals are the ones it held when an open call's clauses hold some
  too (4.0.0).

- torch's, tensorflow's and opencv's names are offered after an unknown
  procedure by builds of the three (3.91.1; checked on 3.93.3).

- A Zeytun warm's and tensor row's request over HTTP, and their failure
  line, are declared foreign calls where they may wait (`coco_zt_get`,
  `coco_g_away`; 3.92.4).

- The not-together warning is kept while a clause is stored and said
  after the store, a declared foreign call where stderr may wait (3.92.3).

- The tracer's port lines to stderr are declared foreign calls where
  stderr may wait (3.92.2).

- A load's own reports to stderr -- its ERROR and Warning lines, a
  reader's warning, a load directive's report -- are declared foreign
  calls where stderr or stdout may wait (3.92.1).

- A write to a pipe whose reader falls behind is a declared foreign call:
  the console's writes and flushes, and library(stream)'s writes, flushes and
  closes, where the descriptor may wait (3.92.0).

- A loadable module whose entry is written by hand -- torch, tensorflow,
  opencv, bigint -- says its names, and once the program imported it they
  are among the suggestions after an unknown procedure: each makes its
  dispatcher's lookup and its names from one table (`coco-emit-dispatch-cond`
  and `coco-library-names` in lib/sdk.cicili; 3.91.1).

- A library's export the program CALLS is imported into user, as swipl's
  autoload: current_predicate/1 names it, current_module/1 its library, and
  an unknown procedure's near names offer it (3.91.0).

- A loadable module's predicates (a `.so` built with `coco-deflibrary`)
  are among the suggestions after an unknown procedure once the program
  imported the module: its C rows and its Coco half's heads, which the
  object names in `coco_library_names` (3.89.0).

- A `-s` script that is not there says swipl's `script_file `F' does not
  exist` under `Prolog initialisation failed:`, exit 1, and `-s F` reads
  F.pl as swipl's script load does (3.88.2). A name with a quote in it is
  written with the engine's doubled quote, `'no''q'`, where swipl's is
  `'no\'q'`: the engine's own messages keep it.
- A directory named as the `-s` script says swipl's `script_file `F' does
  not exist`, with no `(is a directory)` comment, which an include of it
  keeps (3.88.1).
- A library's export the program imported -- by use_module/1,2, its import
  list or its except/1, and the other loads current_predicate/1 counts -- is
  among the suggestions after an unknown procedure, listed as user's
  (3.88.0).
- A name past ASCII in the suggestions after an unknown procedure is
  compared by the bytes swipl's dwimMatch reads: Latin-1 for a name of
  characters up to U+00FF, a wide name's first character's bytes (3.87.1).
- `subterm_positions(P)` of a text's read: `read_term_from_atom/3` and
  `term_string/3` bind P to swipl's positions (3.87.0).
- The REPL corrects a goal whose name is near a defined predicate of its
  arity, asking `Correct to: "foo(x)"?` as swipl's toplevel does (3.85.0).
- What thread_join/2 gives for a thread that raised (3.84.1): swipl's
  `exception(Ball)`, the ball as a term.
- `print_message/2` and `sumlist/2` (2.16.0).
- `thread_initialization/1` runs its goal now and again at the start of every
  later thread (3.82.2).
- `thread_create/3` and its options (3.82.3).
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

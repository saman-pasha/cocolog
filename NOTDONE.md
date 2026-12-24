# What is not done

As of cocolog 5.4.0, 2026-12-24.

This file lists what STATUS.md's entries left NOT DONE and is still open.
Each item was checked against the entries after it and, where there was
doubt, against the binary and swipl 9.0.4. Each item names the entry it
comes from: "3.0.3" is the STATUS.md entry whose heading ends `(3.0.3)`, and
that entry has the detail.

## Gaps against swipl

- **The suggestions after an unknown procedure** (3.3.0): a library predicate whose FIRST call was a library's own is not
  imported by the program's later call (3.91.0), so it is not suggested
  and current_predicate/1 does not name it: the step asks once a functor,
  and the later call takes what the first left. The member/2 that
  library(print_message) calls to write an unknown procedure's near names
  is one. Asking at every call would put a question in the step's fast
  path. Also not swipl's: the engine's own C rows of a library
  (listing/1, portray_clause/1) import nothing.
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
- **A file that asks for its own helper by calling it** (4.5.0).
  `:- if(\+ catch(helper(_), _, fail))` still meets, in a file read again, the
  clause the file gave last time, so the helper is there after every other read.
  current_predicate/1 and predicate_property/2 do not count such a clause; a call
  would have to ask at every step.
- **What swipl's tabling has and cocolog's has not** (5.1.0).
  - Undefined answers: a `tnot/1` that depends on its own answer raises
    `representation_error(well_founded_semantics)`, and there is no `undefined/0`.
    swipl keeps each answer's condition and settles it as the tables complete.
  - Tables that follow the facts they were made from (`incremental`, `monotonic`),
    limits on answers and on the size of a call (`max_answers(N)`,
    `subgoal_abstract(N)`), one table for several threads (`shared` is taken and is
    each thread's own), and the tries themselves (`trie_new/1` and its kin).
  - A machine that is filling a table gives no part of its search away to a split,
    and an evaluation holds its tables in memory: nothing puts them on a disk but a
    turn's end.
- **What attributed variables do not do yet** (5.2.0).
  - `library(clpfd)` works on 64 bits, and `library(clpb)`, `library(chr)` and `library(clpr)`
    are not carried. swipl's clpb.pl shares six names with clpfd.pl, and here a
    program that loads both would have the clauses of each in one predicate.
  - A closure that library(clpfd) builds at run time (`G =.. [F, X], call(G)`) is the
    program's predicate where the program has one of the name.
- **An operator that a module's file declares and does not export** (5.2.0) is everybody's, as
  through 5.1.0, unless it stood already. swipl's is gone when the file's text is read. A
  program's module that a cocolog of today reads may count on it.
- **What libcocolog does not do** (4.9.0; libswipl does).
  - A C function that is a predicate answers once: it cannot leave a choice point, and
    it may not call the engine back.
  - A goal goes in as text and a value comes out as text. There is no call that builds a
    term for a goal or takes an answer's apart; a predicate in C can do both.
  - An engine has one search at a time, where swipl nests them. A process may have many
    engines, each with its own program, and one knowledge base for all.
  - It has not been tried on a Mac, where `make lib` links `libcocolog.dylib` and
    test/libcocolog.pl is skipped, and there is no archive there.

## cocolog's own limits

- **What a knowledge base keeps of what a program's file loads** (5.4.0) is its name: a library's, or
  the path of a module file of the program's own. A process reads them at its first call that
  nothing defines, so their operators are not there for the text of a `query`; a library has to be
  on that process's path, and a file where it was. Over a green world, which loads nothing,
  the call is unknown as before. A name stays when the file no longer loads what it says, as
  nothing says which file it came from: a process then reads one more, once.
- **autoload/1,2** (5.4.0) read every file that is due at the first call that nothing defines, where
  swipl reads the one that has the name, and find a name that autoload/2's list does not say.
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
- **A copy of an embedded store** (3.0.3). Each library(flow/debug) window over
  `embed(Dir)` gives its child a copy of the store, so with `windows=N` every
  window running at once holds a copy of the store's size on disk. The copy ships
  its commits to nobody (4.2.0). A copy made by hand of a store that replicates
  does, to the original's standby: delete `replica` from it first.
- **What the first look at a store does not find** (4.4.0). A hexmap whose marks
  are wrong and not gone -- a page called free that holds rows, beside others that
  say so -- opens, as the engine cannot tell it from room a vacuum made. The rows
  it calls free are lost at the next write over them.
- **A module's own stdio** is no declared foreign call: a green task whose module
  prints to a full pipe holds up every write in the world.
- **json_read_dict/2,3 is slow** (5.3.1): 1 MB in 3 s where swipl takes 0.4. A value's text is
  collected from the stream, then parsed, then made a dict, each by clauses.
- **A term of shared halves as a text** (4.9.0, 5.3.0). `f(X, X)` made N deep is N cells
  and 2^N parts. The heap, copy_term/2, findall/3's answers, a ball and a global keep
  the sharing; what goes to a channel, a thread or a green task goes as text, which has none.
  swipl's message queue keeps it.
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
- **A key that the knowledge base itself keeps** (4.8.0). Two sessions that each look
  for `seen(x)`, find none and assert it leave two, unless each asks for
  `zigurat_hold(seen/1)` first, which makes the second wait and look again. It binds
  those who ask and nobody else: no declaration says of a predicate that its facts
  are there once. Over a server whose procedures are older, nothing is held.
- **A session reads a predicate once** and does not see what others commit to it
  afterwards, until a turn of its own that changed it is rolled back: a thread's
  run and a pool's request read it anew each time. What it writes is right all
  the same: it touches no row it has not read, and what it adds with assertz/1
  or asserta/1 goes past what others have added. A clause put BETWEEN two, as a
  file read again puts one, goes between the two it read.
- **abolish/1 and a clause another session adds** (4.3.0): it takes the clauses
  this session read and withdraws the declaration. What others have added since
  stays, and is a predicate again for whoever reads it.
- **What a file's load changed is no part of the turn** (4.2.1): a program that
  consults a file and rolls back has the file's clauses still, and they come to
  the store with its next commit. So do flags and nb_setval/2's globals stay,
  and what a goal asserts inside with_local_clauses/1.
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
  `work --split`; 4.6.0). A split shares one query's search between machines,
  and these are the parts of the problem left open:
  - **One snapshot for all the pieces, without a copy.** Each turn is one
    transaction and reads the knowledge base as committed when the turn
    begins, and the pieces of a query take their turns at different times. So
    library(distribute) gives a query a knowledge base of its own, a copy taken
    in one SNAPSHOT transaction (`cocolog copy`), at the copy's cost: 0.5 to
    0.9 s for 20 000 clauses over the server. Both ways to spare it were built to
    try, and neither is taken:
    - *A query pinned to the moment it started at.* The engine can be made to read
      as of an earlier moment; the versions are there until a vacuum or a change of
      an index's kind, after which the answers are silently of no moment at all. It
      takes a record in the store of every pin, a vacuum that respects them,
      procedures that take the moment, and a refusal of the query's own writes, and
      it ends at a restore and at a promotion. It pays past a million clauses.
    - *A copy written in packs*, many clauses a row: 3 to 6 times cheaper to make
      (200 000 clauses in 0.8 s for 4), and every reader and writer of a clause's
      row would have a second kind of row to know, a green task's write and a dump
      among them.
    Several queries that only read can share one copy: `dist_copy/2`, then
    `kb(To)` with `snapshot(false)`.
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
    passes them by, so a search inside an if-then-else's condition, or under
    catch/3 or setup_call_cleanup/3, is not shared. To share one, the taker's
    answers would have to wait until the cut is passed or the catch is left,
    which only the piece that holds it can say: an answer that is an answer only
    if another machine's turn ends one way is another kind of row, and every
    reader of the answers would have to ask it.
  - **A piece past the query's end is dropped at its next turn**, not in the
    middle of the one it is in.
  - **`;`, select/3's elements, append/3's splits and a program's own recursive
    generator go to one piece whole** past the alternative in hand. Over such a
    choice point the pieces form a chain, each starting one alternative after the
    one before it.
  - **AND-parallelism is opt-in and strict (3.93.0).** library(andpar)'s
    `A & B` runs B as a green task only when A and B share no unbound
    variable at the call; a plain `,` still runs in order, nothing finds
    independence by itself, and B's answers are all collected (a B with
    infinitely many never joins).
  - **A hungry row of another host's dead worker stays** in
    `cocolog::hungry`. Busy workers pass over the row of a process that is
    gone, and `cocolog reap` takes it away; a worker on another host cannot be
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
  - **No commit without every standby** (4.7.0: `replicate A,B`). All of them
    hold a commit before it is made, which keeps them one state and fences an
    old primary after any of them is promoted -- and one that is down stops the
    primary's every commit until the operator leaves it out. Some of them being
    enough would need a promotion to take the others away from the old primary, a
    vote the wire does not have; and a primary that commits alone and catches its
    standby up later has no fence at all. Nor does a standby ship on to another:
    several say the same and lose nothing by it.
  - **A standby is one process's.** It holds its store as any process
    holds an embedded store: nothing reads the standby's store while it
    serves, and it serves one connection at a time. One that says nothing is
    dropped after half the standby's wait (`COCOLOG_STANDBY_WAIT`/2, 30 s), so a
    primary whose host died holds it that long at most; and whoever can reach its
    port, with no secret, holds it five seconds at each try.
  - **The secret is one, and whoever holds it is trusted.** `--secret FILE` keeps
    out those who do not. A holder can pose as either end, and a standby that
    says it holds a commit is believed. Without a secret the wire is in the clear
    and trusts whoever reaches it: the loopback, or a network that is trusted.
  - **Two copies of one primary's directory** (4.7.0) are told apart, and each
    commit of either sends its whole store: the standby holds what the last one
    committed, and which of the two is the primary nothing says. Delete `replica`
    from a copy.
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

- What a program's file loads, a library or a module file of its own, is there for the next
  process over the knowledge base; `autoload/1,2` load (5.4.0).

- What a review of 5.2.0 and 5.3.0 found, of attributed variables, constraints, captures of the
  output, operators, single-sided rules and suspended queries (5.3.1).

- `library(option)`, `library(gensym)`, `library(debug)` and `library(strings)`;
  `open_string/2`, `read_string/3,5`; `current_predicate/2`; `create_prolog_flag/3`;
  `predicate_options/3` as a directive; read_term/2's comments(C), syntax_errors(H),
  double_quotes(Q) and singletons(warning) (4.10.0).

- A C program that holds cocolog, `libcocolog` and `cocolog.h`; a search stopped at a
  limit of inferences and gone on with in place; a report of a term whose tree is past
  counting (4.9.0).

- A suspended call goes on where it stood though another session has written its
  predicate since (4.8.1).

- A file that two sessions consult at the same moment is there once, and what two
  sessions add under `zigurat_hold/1`; the outbox's key is UNIQUE; a thread's first
  call of `open/3` loads library(stream) (4.8.0).

- Threads that load the same files, or that declare operators, at the same moment
  (4.7.1).

- exists_source/1,2, and a load by the program's own file_search_path/2; an
  include of a library cocolog compiles in; whether a predicate is there, asked by
  a process that has not read it, and by a file that is read again; the near names
  of an unknown procedure that only the knowledge base holds (4.5.0).

- Every green task's writes are its own, whichever worker runs it, and a file that
  a task consults is one write; `vacuum_kb/0,1` leaves the turn's changes alone;
  Zeytun's request for a predicate, and the line that says it failed, hold up no
  write; an embedded store whose hexmap is emptied, cut or zeroed is refused at its
  open; a program that waits for its own child over its own store is refused
  (4.4.0). `sequence has no memory to read` is no damage: it is a sequence nobody
  has drawn from.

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

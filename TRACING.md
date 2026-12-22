# Tracing

cocolog carries a four-port tracer: `Call`, `Exit`, `Redo` and `Fail`
lines in SWI-Prolog's own format, written to stderr for every goal the
engine proves. It is held to SWI port for port by the suite's `trace`
case, so a trace read here reads the same as one read there.

## Turning it on

```console
$ cocolog --trace run program.pl "goal"
$ cocolog --trace --kb demo query "ancestor(tom, X)"
```

`--trace` traces the whole run, in any of the four knowledge-base
arrangements. From inside a program, `trace/0` switches the tracer on
from the next goal and `notrace/0` switches it off at once, exactly as
SWI's do — so a single predicate can be bracketed:

```prolog
..., trace, the_suspect(X), notrace, ...
```

Neither appears in its own trace. The ports go to stderr and the
program's own output to stdout, so the two never tangle:

```console
$ cocolog --trace run program.pl "goal" 2>trace.txt
```

`--backtrace` runs the same tracer and prints nothing: what it keeps is
for an error's backtrace (below), which then names every call the error
was raised in.

## Reading the ports

```console
$ cocolog --trace query "member(X, [a,b]), X == b"
   Call: (1) member(_G0,[a,b])
   Exit: (1) member(a,[a,b])
   Call: (1) a==b
   Fail: (1) a==b
   Redo: (1) member(_G0,[a,b])
   Exit: (1) member(b,[a,b])
   Call: (1) b==b
   Exit: (1) b==b
```

Each line is `Port: (Depth) Goal`.

* **Call** — the goal is entered, printed as it stands, before so much
  as a clause head is looked at. The depth is how many calls deep the
  proof is; siblings share one.
* **Exit** — the goal has proven, printed with everything its proof
  bound: `sum([2], _G75)` goes in, `sum([2], 2)` comes out.
* **Redo** — backtracking re-enters the goal for another way, printed
  with the bindings just undone — which is why the `Redo` above shows
  `member(_G0, [a,b])` again, not `member(a, [a,b])`. It is printed for
  two things, as SWI prints it for both: a call that had **exited** asked
  for another answer (the `member/2` above), and a call whose clause
  **failed** going on to its next clause (`Call`, the clause's ports,
  `Redo`, the next clause's) — a retry within one search for an answer.
  Only the first says the call is nondeterministic: a predicate of fifty
  clauses each guarded by a cut shows a Redo for every clause it passes,
  and is deterministic all the same. Count a Redo that follows an `Exit`
  of the same call; `library(flow/debug)`'s XML marks each redo
  `exited="true"` or `"false"` (1.10.25).
* **Fail** — the goal is out of ways, for good.

Every `Call` eventually meets its `Exit` or its `Fail`; a `Redo`
reopens the pair. Determinate goals — builtins, `is/2`, comparisons —
show `Call`/`Exit` or `Call`/`Fail` and never `Redo`.

## What counts as a goal

User predicates, the builtins (`=`, `is`, the type tests, comparisons —
all of them), `true` and `fail`. The control glue does not: `,`, `;`,
`->`, `*->`, `!`, `\+` and `call/N` never print a port of their own,
which is SWI's reading too. What they *do* is visible through the goals
inside them — and through four subtleties the tracer reproduces
deliberately, because SWI has them:

* **Taking the other arm is a Redo of the call it sits in.** A `;` in a
  clause body, the else of an `->`, the way out of a failed `\+` — each
  prints `Redo` on the *enclosing* call, bindings undone. At the
  toplevel there is no enclosing call, and nothing prints.
* **...but not where a `\+` fails into it** (3.78.5). A `\+` whose goal
  succeeds fails its clause with no port of its own (SWI's `C_FAIL`), and
  where the newest choice point is the clause's own — a `;`, an else,
  another `\+`'s, or the clause's next clause — SWI takes it with no
  `Redo`: a shallow backtrack. So does the tracer: `p :- \+ \+ atom(a).`
  prints the Call and Exit of `atom(a)` and no Redo of `p`, and neither
  does `p :- \+ atom(a).  p.` taking its second clause. A choice point of
  another call first (one that exited with an answer left, a recursive
  call's own, a builtin's walk: arg/3's, clause/2's), a port printed on
  the way (`fail`, a builtin's Fail, a call's), not/1's own fail (a frame
  of SWI's, which fails deep) and a call past call_with_depth_limit/3's
  limit (whose `[depth-limit exceeded]` Fail SWI prints and cocolog does
  not) make it deep, and its Redo is printed, as is the Redo of every
  frame the backtrack takes after the first. A bare `->` or `*->` makes
  no choice point at all, so its condition failing prints no Redo either,
  nor does once/1's goal failing. Through 3.78.4 each of these printed
  the clause's Redo.
* **A deeper Redo reopens its ancestors.** Once backtracking re-enters
  a call's subtree, that call is live again, and its `Fail` prints when
  the failure finally crosses it — even though its own `Exit` had
  already been reported. Only the calls the Redo is *inside*: in
  `d0, member(X, [1,2]), X > 5` the `d0` that exited before `member/2`
  was called stays exited, and SWI fails it no more than cocolog does
  (through 1.10.22 every shallower call below a Redo was reopened, and
  `Fail: d0` was printed).
* **A cut does not hide a Fail.** `cutfail :- !, fail.` prints
  `Fail: cutfail`, as SWI does: the cut takes away the call's other
  clauses and everything its body left to try, but under trace the
  call's own frame stays, spent, and failing back into it is the call's
  `Fail` — or nothing, once it has exited. Through 1.10.22 the cut took
  that frame too, and every call whose clause cut and then failed ended
  with no `Fail` at all (in a window, a call with no end: the
  `fate="open"` of `library(flow/debug)`).
* **Heads that cannot match make no noise.** A call that exited and is
  later backtracked *past* — its remaining clause heads all failing to
  unify — is discarded in silence. That is the quiet SWI's clause
  indexing buys by never keeping the frame at all; cocolog, which tries
  clauses in order, buys the same silence by remembering the exit.
* **The engine's own plumbing is invisible.** The `fail` a bare `->`
  desugars to, the `true`/`fail` arms of `\+` — the program never wrote
  them, so the trace never shows them.
* **A structure call/1 runs is a level of its own** (3.78.4). SWI's
  `call/1` compiles a control structure into a clause of its own and runs
  it in a `'<meta-call>'/1` frame: no port, a level below the call, and
  hiding nothing. The tracer does the same, so in `p :- G = (q(X), X > 1),
  call(G).` the structure's `q/1` and `>/2` are two levels below `p`, not
  one; a builtin among them is a port inside a library's clause too; and
  a `;` in it retried is no `Redo` (the frame it is in is no port). Its
  qualifiers come off first (`call(user:(a, b))`), and a variable goal (`G`
  alone in a body), forall/2's condition and action, setup_call_cleanup/3's
  goal and a structure that is findall/3's, aggregate_all/3's or
  call_limited/3's goal stand in one too. Through 3.78.3 the structure's
  goals stood at the call's own level.
* **A control predicate SWI calls as a predicate is a port** (3.78.6).
  Where SWI's machine calls `,`, `;`, `->`, `*->`, `\+` or `$` by name --
  call/N whose closure names one (`call(',', a, b)`, maplist/2 over
  `','(a)`: I_USERCALLN resolves a predicate by its functor and compiles
  nothing), and a setup, a cleanup, with_output_to/2's goal or format/2's
  `~@` goal that is such a structure (callProlog() calls a goal C runs as
  a predicate) -- it runs boot/init.pl's clause of it, a port whose body
  meta-calls the structure. The tracer does the same:

  ```
     Call: (1) ct1
     Call: (2) ct_a,ct_b
     Call: (4) ct_a
     Exit: (4) ct_a
     Call: (4) ct_b
     Exit: (4) ct_b
     Exit: (2) user:ct_a,user:ct_b
     Exit: (1) ct1
  ```

  for `ct1 :- call(',', ct_a, ct_b).`: the parts two levels below the
  port, in its clause's `'<meta-call>'/1` frame, and its Exit said of
  user, as swipl's `meta_predicate ','(0, 0)` makes it. A goal C runs
  (with_output_to/2's, `~@`'s) stands two levels below its builtin, under
  callProlog()'s own frame, and a structure there is that port a level
  deeper still. Through 3.78.5 call/N ran the structure in place, a setup's
  or a cleanup's structure was a frame of the machinery's (`'$c_and'/2`),
  no port, and with_output_to/2's goal stood one level below it.
* **call/N is a port where SWI calls it as a predicate** (3.78.8). SWI's
  call/1 to call/8 are predicates of boot/init.pl (`call(Goal) :- Goal.`),
  which its compiler calls in place where they are written -- in a clause,
  in a structure it compiles -- and which a meta-called goal resolves to as
  to any predicate: a frame, a port that hides what the system does in it
  and shows a program's predicate, its goal a level below. The tracer does
  the same: `G = call(p, X), G`, `once(call((a, b)))`, a goal C runs
  (`with_output_to(S, call(p, X))`), and a conjunction's later part that a
  variable of a meta-called structure made call/N as it ran
  (`call((G = call(a), G))`) each print `^  Call: call(p, _)`, its Exit
  saying the closure of user (`call(user:p, 1)`). call/N of `@` is SWI's
  @/2 there, a port whose goal stands two levels below it, a
  `'<meta-call>'/1` between that hides nothing (so a builtin in its goal is
  a port), and a call/1 of `@(G, M)` has that meta-call frame too; call/N
  of `|` names no predicate, the unknown procedure, its Call printed
  (`Call: a|b`). Through 3.78.7 call/N was no port anywhere, call/N of `@`
  ran the construct in place, and call/N of `|` ran `;`.

## A library's calls

Since 3.27.0 the tracer shows what SWI's shows of a library (its
`isDebugFrame`): a library predicate, or a builtin, that a program's
clause calls is a port, and what it calls is not — its helpers and the
builtins they call — but a predicate of the program's that it calls back
is (max_member/3's order, forall/2's action). Through 3.26 every helper's
ports were printed (`'$member_'/3`, `'$nth_gen'/5`, `'$between_n'/3`).

* **Which predicates hide what they call.** The builtins and the C
  predicates of the compiled-in modules (green's too, library(async)'s C
  half), and every predicate a read defines while `generate_debug_info` is
  `false` — swipl's flag, which cocolog's own system libraries set at
  their head as swipl's set it: lists, builtins, dcg, files, library,
  print_message, async and the vendored aggregate and ordsets. apply,
  pairs, assoc and yall are debuggable in swipl, and here too.
* **A program can do the same.** `:- set_prolog_flag(generate_debug_info,
  false).` in a file hides what the predicates after it call, until the
  flag is true again; the file's end puts the flag back, so the next file
  read is the program's again. A predicate's first clause decides, as
  swipl's `assert_term` decides it, and a later clause of it with the
  flag true does not undo it. A program's own definition of a library's
  name (`member(z, [z]).`) is the program's (4.0.0), and what it calls is
  shown; the library's, which the libraries go on calling, is as hidden as
  it was.
* **A Redo inside a library call is the call's.** A retry of a helper's
  choice point is printed as the `Redo` of the library call the program
  made, once that call has exited — `Redo: member(_G0,[a,b])` above —
  and nothing while it has not, as SWI's `dbgRedoFrame` reports it.
* **A predicate whose name begins with `$` is no port** (3.78.3), wherever
  it is called and whoever defined it, as none of swipl's is: its
  resetProcedure() sets TRACE_ME on no such predicate, a program's own
  `'$dx'/1` among them. What it calls is shown or hidden as anything's is,
  so a program's `$` predicate hides nothing (`'$dy' :- atom(a)` shows
  `atom(a)` a level below its caller). A retry inside one is the `Redo` of
  the library call it is in, where its caller hides its children, and no
  `Redo` at all where its caller hides nothing: the call it is in exits
  again with no `Redo` before it, as swipl's. Through 3.78.2 each was a
  port, and its retry its own `Redo`.
* **A builtin's search is its own.** findall/3, forall/2 and
  call_limited/3 run their goals in the builtin's context, as swipl's
  clauses for them (and for call_with_inference_limit/3) do, so a library
  call in them is hidden; with_output_to/2, which swipl runs as a query
  of its own in C, shows a library call in it. A retry inside the search
  reaches no `Redo` of the program's past it.
* **setup_call_cleanup/3 stands where swipl's does** (3.78.3). Its setup
  is four levels below the call, its goal two, a cleanup three where the
  goal exits, fails or raises, and two below the clause whose cut takes
  the frame (a caller's cut, the query's). swipl's frames between them are
  its VM's (I_CALLCLEANUP, frameFinished(), the query sig_atomic/1 opens);
  cocolog's are the clauses of its builtins' Prolog half, `'$scc_run'/1`
  and the rest, whose bodies the printer runs at the levels swipl's frames
  stand at. None of them is a port, wherever it runs (`$` names, above):
  through 3.78.2 a cut
  printed `'$cleanup_call'(!, Catcher, Cleanup)`'s Call and Exit in the
  program's clause, the goal was three levels down and a cleanup four or
  five, and a raise in the goal printed a `Redo` of `'$scc_raised'/4`. A
  setup and a cleanup are queries of their own, as swipl's callProlog()
  runs them: a builtin or a library call there is shown, as at the
  toplevel (`atom(a)`, `lists:member/2`); the goal is in
  setup_call_cleanup/3's frame, and a library goal is hidden, its retry
  setup_call_cleanup/3's `Redo`. A setup `true` is no port (swipl's
  sig_atomic/1 runs it as nothing); a setup `fail` and a cleanup's `true`
  are. A setup or a cleanup that is a control structure is swipl's since
  3.78.6: the structure's own predicate, `Call: a, b`, a port (the bullet
  on the control predicates, above), its parts in the meta-call frame of
  its clause below it; through 3.78.5 it ran in a frame of the
  machinery's (`'$c_and'/2`), no port, its parts where swipl's stand
  since 3.78.4.
* **A `;` written in a builtin's goal is no `Redo`** (3.78.3): findall/3's,
  forall/2's, call_limited/3's, with_output_to/2's -- the goal's call is
  no frame of the search's own, and through 3.78.2 its retry was a `Redo`
  of the builtin's call, or in with_output_to/2's of the heap's first term
  (`Redo: (2) trace`). A structure that is findall/3's, forall/2's or
  call_limited/3's goal stands in a meta-call frame since 3.78.4, which
  shows a builtin in it (`Call: fail`); swipl's findall/3 runs it frames
  deeper than cocolog's search (COMPAT.md), and with_output_to/2's is
  swipl's `','/2` port, as cocolog's is since 3.78.6.
* **The recorder keeps every call.** The printer (`trace` 1) hides; a
  window's recorder (`library(flow/debug)`) records every call, a
  helper's too, where its chart and its profile need them, and the quiet
  trace (`--backtrace`) prints nothing either way. The depths count every
  call, a hidden one too, as SWI's levels do. The meta-call frame (3.78.4)
  and the shallow backtrack (3.78.5) are the printer's alone: the recorder
  keeps 3.78.3's levels, and records the Redo of a retry a `\+` failed
  into.

## How it is held to SWI

`test/trace.pl` — the `trace` case of `make test` — asks both tracers
the same thirty-three queries over `test/trace-program.pl`, since 3.27.0
thirty-two over `test/trace-library.pl` (library calls, a callback, a
search, `generate_debug_info` false and back, a second file after it), and
since 3.78.3 twenty-three over `test/trace-cleanup.pl` (setup_call_cleanup/3's
setup, goal and cleanups; the two that raise held whole since 3.78.7,
swipl's Exception port not shown, and through 3.78.6 from its call on,
cocolog's catch/3 then no frame), ten
over `test/trace-dollar.pl` (`$` names: a program's, a library's, a
builtin's) and findnsols/4's two whole, since 3.78.4 forty-three over
`test/trace-meta.pl` (structures call/1 runs: their levels, a cut and a
retry in one, a library's clause, qualifiers, a variable goal, forall/2's
parts, setup_call_cleanup/3's goal), since 3.78.5 forty-nine over
`test/trace-shallow.pl` (a `\+` failing into its clause's `;`, else,
`\+` and next clause, and the deep backtracks beside them), since 3.78.6
fifty-two over `test/trace-ctlpred.pl` (the control predicates: call/N's
closure, a setup, a cleanup, with_output_to/2's and `~@`'s goal) and the
ports at one depth of thirteen of them with their qualifiers kept (the
qualifiers are said apart there: swipl's Call shows the arguments as the
caller gave them, its Exit said of user), since 3.78.7 eighty-two over
`test/trace-ctlframe.pl` (once/1, ignore/1, not/1 and catch/3 as ports:
their goals' levels, a structure in them, a library call hidden in them,
a retry in them, catch/3's recovery and a ball it took; swipl's
Exception port not shown) and the ports at one depth of fourteen of them
with their qualifiers kept, and three of `test/trace-taken.pl` (not/1 and
ignore/1 a program took over), since 3.78.8 fifty-two over
`test/trace-calln.pl` (call/N as a predicate: a meta-called call/N, a
variable bound to one, a goal C runs, call/N of `@` and of `|`; swipl's
Exception port not shown) and the ports at one depth of eleven of them
with their qualifiers kept, and
compares the port lines one for one: same ports, same order, same relative
depths, same goals. Three things are normalised first, because the two
writers are entitled to them: the depth base (SWI's toplevel starts about ten
frames deep, cocolog at one), the names of unbound variables (`_438`
there, `_G34` here), and spacing inside terms. The case SKIPs without
`swipl` on PATH. What swipl has no line for -- a program's clause joining a
library predicate, with_output_to/2's query, call_limited/3,
print_message/2, async_workers/1, a fact under a module's name -- is held
to cocolog's own lines.

Knowing divergences, all outside the ports themselves (COMPAT.md): SWI
jumps several frame depths entering a `findall` (its inner machinery,
hidden) where cocolog's inner engine is one deeper than the call; SWI
says the goal of a `system:` call of once/1, ignore/1, not/1 or catch/3
of system at its Exit, where cocolog says it of user; SWI's compile of a
meta-called structure meets a variable of it as it stands then, so a part
a construct hands over (`\+`'s goal, `->`'s condition) that a variable made
call/N as the structure ran is a call/N frame there and none here, a
variable made a control structure (`call((G = (a, b), G))`) is a
`'<meta-call>'/1` there and runs in place here, and a variable bound to
call/N before a structure built with it was called is in place there and
a frame here; SWI prints throw/1's Call where its caller hides
nothing, and the Exception ports, where cocolog has none; a meta-predicate SWI writes
in Prolog says its module-sensitive arguments of user at its Exit
(`setup_call_cleanup(user:a, user:true, user:b)`), where cocolog's shows
them as written unless cocolog declares it too; apply's helper
is `maplist_/3` there and `'$maplist_'/3` here; a clause whose body is
`true` alone is a fact to SWI's compiler and prints that `true`'s ports
here; a call past call_with_depth_limit/3's limit is SWI's `Fail:
[depth-limit exceeded] G` and here no line (and a builtin whose own frames
below it pass the limit, memberchk/2's or findall/3's, SWI's Call and
Fail), and SWI's debugger calls the goals its compiler puts in place
(`true`, `=/2`), which the limit then counts, where cocolog keeps them in
place; and SWI prefixes meta-predicates
with `^` and library goals with their module (`lists:member`) — cocolog has
neither modules nor the prefix.

There is no interactive mode — no creep, skip or leap at a leashed
port. The tracer is a printer, and the machine itself is the stepper:
`start`/`step --steps N` advances a suspended machine one slice at a
time, and the two compose — a stepped machine under `--trace` prints
the ports of exactly the inferences that turn spent.

## The inference clock

**A traced run counts what an untraced one counts** (since 1.10.12):
`statistics(inferences, N)`, `call_metered/4` and a machine's turns read
the same number with the tracer on or off, so an inference names the same
goal in both. Through 1.10.11 they did not: the Exit marker below was
taken as a step of its own, and naive reverse of eight, 47 inferences,
counted 93 under `--trace`. And **a machine stepped in turns finishes at
the count of one turn**: `step --steps 12` suspends at 12 (it printed 13,
counting the goal it stopped at, which the next turn counted again).

**A `true` and a `=/2` are no inference** (since 1.12.2), as SWI counts
none for either in a compiled body: those three numbers leave them out,
and a limit in inferences -- `call_metered/4`'s, `call_limited/3`'s, a
turn's `--steps` -- lets them by. The tracer prints their ports as
before, and the clock a window and the recorder number goals by counts
every goal, them among them, so no two calls share a number:
`'$trace_window'/4`'s `from(I)`, `to(J)` and `end(How, I, ...)`, and
library(flow/debug)'s `at step I`, are on that clock, which is a
program's count plus its `true`s and `=/2`s -- its STEPS. Naive reverse
has neither and is 47 by both. Since 1.13.5 library(flow/debug) says
"step" for that clock wherever it prints a number on it (through 1.13.4
it said "inference" for both), and each profile view says both counts:
`the 50 steps of the window 1 to 50, 30 of them inferences (true/0 and
=/2 are none)` -- a replay records each call of either, so the window's
calls of the two are its free steps. A window whose last step is a call
that exits by its marker keeps that Exit (through 1.12.1 the stop came
before the marker).

## Where an error was raised

An error nothing caught is followed on stderr, after its message, by
where it was raised (1.10.17). At full speed that is the goal that raised
it and the goals each engine still had to run, innermost first. With

```prolog
main :- step1(3), write(done), nl.
step1(N) :- N1 is N - 1, step2(N1, R), write(R), nl.
step2(N, R) :- member(X, [1,2]), oops(N, X, R).
oops(N, X, R) :- R is N / (X - X).
```

in `t.pl`:

```console
$ cocolog -s t.pl
ERROR: -s main: //2: Arithmetic: evaluation error: `zero_divisor'
ERROR: In:
ERROR:   _G38 is 2/(1-1)
ERROR:   then write(_G38)
ERROR:   then nl
ERROR:   then write(done)
ERROR:   then nl
ERROR: Note: what each goal had left to run, not the calls it was made in;
ERROR: run with --backtrace to see those.
```

A run at full speed keeps no record of its calls -- the continuation is
the goals still to run, and a call last in its body leaves nothing at
all -- so that is what there is to show. A goal still to run in a body
with an if-then-else, a negation or a disjunction lives in that clause's
environment, which knows its clause, and says so: `then N is N0+1
(clause 2 of len/2)`. Under `--backtrace` (or `--trace`) every call
leaves its `'$trace_exit'` marker on the continuation, and the backtrace
is SWI's, depth by depth:

```console
$ cocolog --backtrace -s t.pl
ERROR: -s main: //2: Arithmetic: evaluation error: `zero_divisor'
ERROR: In:
ERROR:   [5] _G66 is 2/(1-1)
ERROR:   [4] oops(2,1,_G66)
ERROR:   [3] step2(2,_G66)
ERROR:   [2] step1(3)
ERROR:   [1] main
```

* **Inside a builtin's engine** -- `findall/3`, `forall/2`,
  `aggregate_all/3`, `call_metered/4`, `with_output_to/2` -- the goals
  inside come first, then the builtin, then the goals after it: the
  builtin throws the ball again in its own engine and keeps the lines the
  first throw wrote.
* **Each engine shows its first eight entries and its last four**, with
  a count of those between (`... 49 more ...`); a goal past 240
  characters is cut (` ...`).
* **A load's reports have one too**: a directive's, an initialization
  goal's, `initialization(main, main)`'s -- after the message, which stays
  word for word swipl's (`test/directives.pl`). A load under a `catch/3`
  reports its directive's error itself, and so writes its lines.
* **Nothing is written that the message already says**: a goal that is
  itself the whole query asked (`cocolog query 'X is 1/0'`, `:- foo.`
  with `foo` unknown) has no backtrace. `--no-backtrace` turns them off.
* **swipl prints a backtrace only with library(prolog_stack) loaded**, in
  the same `ERROR: In:` shape; cocolog always does.

The lines are written by the throw itself, before anything unwinds -- the
one moment the run is still there to read -- and only for a ball no catch
on the chain of engines would take, so a program that throws and catches
pays a walk over its choice frames and writes nothing. `test/backtrace.pl`
holds both shapes to the letter.

## A window, recorded

The tracer has a second mode, which writes no line: it RECORDS each port
as a term, with what the printer has no port for — the clause a call
entered, each head before it the selection tried that did not unify (a
clause the first-argument index passes over is never tried, and since
1.11.2 is not recorded either), an exception raised and where a `catch/3`
took it. `'$trace_window'(Goal, Options, Events, End)`
runs Goal at full speed, untraced, up to the step a window opens at
(`from(I)`), and records from there (`to(J)`); the window opens in place,
inside whichever engine — a `findall/3`'s too — reaches that step.
It records the ports the printer prints, one for one, but where the
printer hides a call, stands a structure in a meta-call frame or takes a
retry with no Redo (above). A retry's Redo is recorded only once the
retry enters a clause, as the printer writes it (1.10.13; through 1.10.12
a Redo was recorded as every retry began, so a call that had exited and
was backtracked past quietly showed one the printer never wrote). It is
what `library(flow/debug)` stands on: lib/builtins.cicili
has the contract, DESIGN-flow.md 9.5 the plan, and `test/window.pl` holds
the recorder to the printer over the trace case's queries, and a window
to a recording of the whole run, event for event.

A window can also ASK (1.10.16): `ask(Cond, Holds)` proves Cond once
where the run stopped -- its last step, its answer, its failure --
over the bindings the run left there, before anything is undone; Holds is
`true`, `false`, `limit` or `exception(Ball)`. A run stopped at `to(I)`
and asked is how "when did X become 5?" is answered without a debugger
in the run: `library(flow/debug)`'s `flow_when/4` bisects over such runs.

A probe can run under a CLOCK (1.13.3): `time(F, K)` reads the monotonic
clock at the top of every step from step F on, untraced, and hands
back each step's nanoseconds -- from its reading to the next: its
goal's own work, a predicate's head and the guards its clause runs as it
is entered (whose steps no reading separates from their call's, and
read 0), a builtin's whole run, findall/3's own copying apart from its
inner goals' -- all of them (K 0) or the run's last K, as `time(First,
Last, N, Ns)` and `steps(I, [T, ...])` terms, a collection as `gc(I, Ns)`
beside them and in no step's time. The clock reads through the
limit's branch, MAX_STEPS moved to every step and the limit it stood for
kept aside, so a run that does not ask pays nothing (`tools/flow/zero.sh`
counts the same work on nrev, queens and lookup). A reading costs about
35 ns on the four-vCPU box, N of them measured as the probe starts; the
steps are numbered as a replay numbers its events, so a recording of
the same window says whose each one's time was -- `library(flow/debug)`'s
`time(T)` (DESIGN-flow.md 9.5).

A RETRY IS READ APART (1.13.7). Backtracking into a clause frame for its
next clause -- the heads tried, the guards of the clause entered -- works
for the call that made the frame, and it happens inside the step whose
failure led there. Under the clock each reading marks the clause frames
pushed since the last (CLOCKED); backtracking into a marked one reads the
clock where the retry begins, the next reading ends it, and the run's
events carry `retry(I, Ns, Name/Arity)`: Ns nanoseconds of step I's time
were the retry of Name/Arity. A retry still pending when findall/3's search
or the run ends ends there. With `time(F, K)` they are kept only while
their step is among the last K. A run without the clock makes no CLOCKED
frame: the kind is tested by its own equality in `coco_backtrack`, beside
the three it shares a branch with, which kept the step loop's jump table
(queens -0.04 % and lookup -0.02 % of instructions, `tools/flow/zero.sh`).

THE WHOLE RUN, BY PREDICATE (1.15.0): `run_time(R)` is the same clock
from a probe's first step to its end, but a reading charges what passed
to the KEY of the step that ran -- what its goal is named by, read at the
step's top from what the loop is about to take: the functor in the
registers, a goal handed over, a frame's goal, an environment unit's
functor or atom -- and keeps no step's time. A retry goes to the predicate
retried. R is `run_time(Ns, Readings, N, ClockNs, GcNs, Gcs, Rows)`, a
row `r(Key, Steps, KeyNs, RetryNs)` a key (`Name/Arity`, or `none` for
the steps that handed a solution back), and the keys' time and the
retries' are the run's to the nanosecond. It runs about twice as long as
the probe untraced, as `time(1, 0)` does; it is never asked beside
`time(F, K)`, nor with `from(I)`. `library(flow/debug)`'s
`flow_run_time/3` is the probe and the rows by predicate, each one's
readings' cost taken off (`profile=run` from the shell).

`cpu(Open, Total)` (1.13.7) answers the process's CPU clock, in seconds,
from the run's start to where the window opened (`none` for a probe, or a
window the run never reached) and to the run's end: where a window lies in
the run's time, so that one opened over a cold start shows as one.

## A journal, and a replay answered from it

A run is its clauses and whatever came in from outside. With
`journal(record(File))` among its options, `'$trace_window'/4` writes
File: a line `j(I, Module, Name/Arity, CallText, Outcome)` for each
PORTAL call the run makes -- a call of a module that reaches the world:
the clock, the environment, a file, a stream, a socket, a process, a
thread and its channels, the knowledge base under `--kb` -- at step
I, its text as `writeq` writes it (variables `_0`, `_1`, ...), and how it
went: `exit(Goal)` with what it bound, `fail`, `throw(Ball)`, or
`error(Message)`. A float is written so it reads back to the bit. With
`journal(replay(File))` each of those calls is answered from its entry and
NOT RUN -- the file is not appended to again, the thread not started, the
clock reads what it read -- and a replay that leaves the recorded run
stops where it does, its end `diverged(I, Want, Got)`: the journal's call
at step I and the replay's, each `portal(I, Module, Name/Arity,
CallText)` or `none`, for another call where the journal holds one,
another argument, a call the journal holds made early or late, one past
its last, and a call passed by that nothing made. A run without a journal
dispatches exactly as before: the module seam's hooks are wrapped only
while a journal's window runs. The journal is the world's half and no
more: it records no hash of the program or of the clauses its predicates
read, so a replay of an edited program is a run of the edited program,
caught only where one of its portal calls, or the step its run ends at,
moves. `test/journal.pl` holds it to a record and
its replay in one process and in two, under collections every 2000 cells,
and to each divergence; `library(flow/debug)`'s `journal(true)` is the
same pair, a probe that records and a replay that replays (DESIGN-flow.md
9.2).

## How it works

The engine's design pays for itself here. The continuation is a term,
so the `Exit` port is nothing but a marker — `'$trace_exit'(Goal,
Depth, Parent)` — pushed behind a call's body: when the body has proven
its way through to it, the call has exited. Taking it is no inference
(the step the loop counted is given back), so the clock stays the
untraced run's. It sits below the choice
frame's heap mark, so no amount of backtracking into the call can lose
it — the same trick `catch/3` plays with its `'$catch'` term. `Redo`
and `Fail` live on a shadow of the choice stack: one tracer entry per
frame, index-aligned, deliberately **outside** the frozen format — a
machine frozen mid-trace thaws anywhere, carries its pending exits with
it (they are heap terms), and simply starts its shadow empty. Under
trace the last matching clause keeps its frame, because failing back
past it is what prints the `Fail` port; without trace it is popped, as
ever, and a loop runs in constant space. So does a call whose own cut
would take the frame (1.10.24): the cut leaves it, marked SPENT --
nothing to try -- with everything above it gone, and backtracking into
it prints the `Fail` and drops it. Whether a frame is a call's is told by
its depth, never by its goal: a goal can be heap cell 0, the first term a
fresh machine reads, and through 1.10.22 `cocolog --trace run F t` never
printed `Fail: t` for an atom goal `t` written first in the query.

## From Emacs

[cocolog-mode](emacs/README.md) drives all of this. `C-c C-e` traces a
goal over the buffer's file — the rule at point's own `?-` test comment
is the goal offered — into a `*coco trace*` buffer, each port in its
own colour, under whichever arrangement the `cocolog-coco` settings
name. And the tracer runs even when nobody asks: every execution graph
the mode draws (`C-c C-t`) is certified against the cocolog binary on
the spot, and the four-port trace of the rule's first query refreshes
alongside — the mode's own engine draws, coco has the last word.

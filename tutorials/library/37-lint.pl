%% cocolog tutorial 37 -- cocolint: the dialect linter, and why it is clauses.
%%
%% TIER: none. cocolint is a TOOL, not a library, so there is no
%% `use_module(library(lint))'. It lives in tools/cocolint and you run it:
%%
%%     sh tools/cocolint/lint.sh myprogram.pl
%%
%% This lesson loads its two halves directly, which is what `use_module' on a
%% plain path is for:
%%
%%     :- use_module('tools/cocolint/clauses.pl').   the clause reader
%%     :- use_module('tools/cocolint/lint.pl').      the rules
%%
%% WHAT IT IS FOR. cocolog is close enough to SWI that your instincts will
%% compile, and far enough that they will be wrong. Every rule cocolint has
%% exists because the failure it catches is SILENT or nearly so -- a loud
%% failure needs no linter, because the interpreter already names it. A
%% program that writes `"abc"' for a string is handed a list of codes; one
%% that loads library(json) and defines `json_parse/2' adds its clauses to
%% the library's; one that branches on `current_prolog_flag(occurs_check, B)'
%% takes the other branch, the flag being none here. None of the three says
%% so.
%%
%% WHAT THIS LESSON CLAIMS. Nine sections, every claim a must/3:
%%
%%     1  a clause reader is a GRAMMAR, and why a regex will not do
%%     2  the four things that make reading a head hard
%%     3  regions: what is code and what is not
%%     4  the rules are CLAUSES you can query
%%     5  S1's patterns are TERMS, not regexes
%%     6  a term answers WHERE, which is the whole of a finding
%%     7  the negative lookahead POSIX has no form for
%%     8  the dialect card is DATA, with its citations checked
%%     9  running it for real
%%
%% IT NEEDS NO GENERATED FILE. clauses.pl, lint.pl and traps.jsonl are all
%% committed; the blocklist the collision rules consult is not, and section 9
%% says how to make one rather than pretending it is there.

:- use_module('tools/cocolint/clauses.pl').
:- use_module('tools/cocolint/lint.pl').
:- use_module(library(json)).

%% ---- a small helper, so each claim reads as one line ------------------
%% The reader answers a SPAN and the head reader wants the clause's own
%% codes, so this cuts one out. cc_read_head/3 takes the CLAUSE's codes and
%% not the file's -- hand it the file's and every clause comes back with the
%% first one's head, which is a seam worth knowing about.
t37_read(Codes, Clause) :-
    cc_split_clauses(Codes, [Span]),
    Span = at(_, _, _, Len),
    cc_take(Len, Codes, Slice),
    cc_read_head(Slice, Span, Clause).

main :-
    t37_reader,
    t37_head,
    t37_regions,
    t37_rules,
    t37_patterns,
    t37_where,
    t37_lookahead,
    t37_card,
    t37_running,
    format("~ndone~n").

t37_reader :-
    format("~n-- 1. a clause reader is a GRAMMAR~n"),
    format("   clauses.py needed two hand-rolled scanners for this: one to~n"),
    format("   split clauses, one to find the quote and comment regions. Its~n"),
    format("   own comment named the hazard -- two scanners that disagree~n"),
    format("   about where a string ends. Here they are the same~n"),
    format("   non-terminals, so the disagreement cannot be written down.~n"),
    cc_split_clauses("foo(a).\nbar :- baz.\n", Spans),
    must('two clauses, with their offsets', Spans,
         [at(0, 1, 1, 7), at(8, 2, 1, 11)]),

    true.

t37_head :-
    format("~n-- 2. A DCG HEAD OCCUPIES ARITY+2~n"),
    format("   This is the whole reason a regex over heads will not do. A~n"),
    format("   regex answers digit/1; what the store holds is digit/3,~n"),
    format("   because lib/dcg.cicili appends S0 and S. A blocklist built~n"),
    format("   from the regex is under-broad IN EXACTLY THE ARITY THAT~n"),
    format("   COLLIDES: it blocks a name nothing defines and lets the real~n"),
    format("   one through.~n"),
    t37_read("digit(D) --> [D].", Dcg),
    must('digit//1 is digit/3', Dcg,
         cc_clause(at(0, 1, 1, 17), head(digit, 3), dcg)),

    format("~n   A PREFIX OPERATOR TAKES ITS ARGUMENT WITHOUT PARENTHESES.~n"),
    format("   `:- dynamic seen/1.' is dynamic/1, not dynamic/0. Reading it~n"),
    format("   as arity 0 once made the linter reject eight files of~n"),
    format("   perfectly correct code.~n"),
    t37_read(":- dynamic seen/1.", Dir),
    must('the directive is dynamic/1', Dir,
         cc_clause(at(0, 1, 1, 18), nohead, directive(dynamic, 1))),

    format("~n   A Module:Head CLAUSE IS STORED UNDER HEAD. cocolog has no~n"),
    format("   module system, so the qualifier is dropped rather than~n"),
    format("   meaning anything -- verified against the binary, not read off~n"),
    format("   the source. Reading the qualifier as the name was wrong in~n"),
    format("   BOTH directions: it blocked `sandbox', which is free, and~n"),
    format("   missed `safe_meta_predicate', which is taken.~n"),
    t37_read("mod:head(X) :- q(X).", Qual),
    must('the qualifier is stripped', Qual,
         cc_clause(at(0, 1, 1, 20), head(head, 1), plain)),

    format("~n   A 0'c LITERAL IS NOT ALWAYS THREE CHARACTERS. 0'a and 0''~n"),
    format("   are three; 0''' and 0'\\n are four. Assuming three made the~n"),
    format("   escaped quote below open a quote that swallowed the argument~n"),
    format("   list, so this clause read as p/1 PLAIN where the store holds~n"),
    format("   p/3 DCG -- and a WRONG ARITY is the one error a clause reader~n"),
    format("   exists to prevent, because it turns a real collision into a~n"),
    format("   miss.~n"),
    t37_read("p([0'\\',0'\\'|T]) --> [].", Esc),
    must('the escaped quote does not eat the head', Esc,
         cc_clause(at(0, 1, 1, 24), head(p, 3), dcg)),

    true.

t37_regions :-
    format("~n-- 3. REGIONS: what is code and what is not~n"),
    format("   A `.' inside a quoted atom does not end a clause, and a name~n"),
    format("   inside a comment is not a definition. Without the second,~n"),
    format("   yall.pl's /** <module> */ header contributes a bogus~n"),
    format("   call/1..4 to the blocklist.~n"),
    t37_read("q('a. b', 2).", Dotted),
    must('a `.` inside a quote is not the end', Dotted,
         cc_clause(at(0, 1, 1, 13), head(q, 2), plain)),
    cc_regions("p('x'). % hi", Regions),
    must('the quote and the comment, as byte ranges', Regions,
         [reg(2, 5, quote), reg(8, 12, comment)]),
    ( cc_in_region(Regions, 3, [quote]) -> InQ = yes ; InQ = no ),
    must('offset 3 is inside the quoted atom', InQ, yes),
    ( cc_in_region(Regions, 1, [quote, comment]) -> InC = yes ; InC = no ),
    must('offset 1 is code', InC, no),

    true.

t37_rules :-
    format("~n-- 4. THE RULES ARE CLAUSES YOU CAN QUERY~n"),
    format("   That is the argument for writing a linter in this language at~n"),
    format("   all: a rule IS a clause -- a head that names it and a body~n"),
    format("   that says when it fires -- and the tables it reads are facts~n"),
    format("   somebody can list and argue with.~n"),
    findall(R-S, cl_severity(R, S), Sevs),
    length(Sevs, NRules),
    must('every rule, with the severity of each', NRules, 9),
    ( memberchk(n1-hard, Sevs) -> Hn1 = hard ; Hn1 = other ),
    must('N1 -- clauses that join a library file\'s -- is HARD', Hn1, hard),
    ( memberchk(t1-warn, Sevs) -> T1 = warn ; T1 = other ),
    must('T1 -- an import that does nothing -- is a WARN', T1, warn),

    %% ---- AND A FINDING THE CODE MEANS IS ACKNOWLEDGED WHERE IT STANDS.
    %%
    %% Lesson 09 shows a handler naming a context(_,_) by writing one, and
    %% C2 is right about that line: the trap IS the lesson. A comment that
    %% names the finding and says why -- `cocolint: C2 -- the lesson' after
    %% the `%' -- covers its own line, or the next one when it stands
    %% alone, and the reason is required. cl_acks/3 reads them out of a
    %% file's codes and its comment regions; the text below is a quoted
    %% string, so it is no acknowledgement of anything in THIS file.
    AckSrc = "p :- q.   % cocolint: P1 -- shown on purpose\n% cocolint: L1, X3 -- the next line\nr.\n",
    cc_regions(AckSrc, AckRegs),
    cl_acks(AckSrc, AckRegs, Acks),
    findall(Ln-Cov-Ids, member(ack(_, Ln, Cov, Ids, _), Acks), AckLines),
    must('after code it covers its line; alone, the next', AckLines,
         [1-1-['P1'], 2-3-['L1', 'X3']]),
    ( memberchk(u1-warn, Sevs) -> U1 = warn ; U1 = other ),
    %% U1 keeps them honest: one whose finding has gone would excuse the
    %% next thing to land on its line, so it is a finding itself, and so
    %% is one that gives no reason.
    must('U1 -- an acknowledgement that excuses nothing -- is a WARN', U1, warn),

    %% ---- AND A RULE CAN RETIRE, which is the other half of the argument.
    %%
    %% There used to be a rule D1 here, and this lesson used to check it: a
    %% directive outside an accepted fourteen ABORTED THE WHOLE CONSULT, so
    %% `:- initialization(main).' meant a file that loaded nothing at all.
    %% The engine changed -- a directive is a GOAL now, run where it stands,
    %% and one that fails or throws is reported while the load carries on --
    %% and the rule went with it: row, pattern, clauses and this check.
    ( catch(cl_severity(d1, _), error(existence_error(_, _), _), fail)
    -> D1 = still_here
    ;  D1 = retired ),
    must('D1 retired with the divergence it named', D1, retired),
    %% AND A1 WENT THE SAME WAY (2.0.0). It flagged an integer literal past
    %% 61 bits, which the reader took and arithmetic wrapped in silence;
    %% integers are 64 bits now, a literal past them is a syntax error by
    %% name and a result past them evaluation_error(int_overflow), so there
    %% is nothing silent left for it to point at.
    ( catch(cl_severity(a1, _), error(existence_error(_, _), _), fail)
    -> A1 = still_here
    ;  A1 = retired ),
    must('A1 retired when integers became 64 bits and loud past them', A1, retired),
    format("   A rule is a clause, so retiring one is DELETING a clause --~n"),
    format("   and a lesson that still asked about it would fail until~n"),
    format("   somebody said what changed. Which is the argument for~n"),
    format("   writing the checks as goals rather than as prose.~n"),

    true.

t37_patterns :-
    format("~n-- 5. S1's PATTERNS ARE TERMS, NOT REGEXES~n"),
    format("   library(text) does bind a POSIX engine, and porting the~n"),
    format("   fifteen banned forms to it loses six things, THREE OF THEM~n"),
    format("   SILENTLY: \\d becomes a literal `d'; a lazy .*? compiles and~n"),
    format("   is greedy; lookaround fails with no error; [^\\n] reads as~n"),
    format("   \"not backslash, not n\"; a pattern regcomp REJECTS looks~n"),
    format("   exactly like one that missed; and there are no flags.~n"),
    ( cl_match(seq([bstart, lit(write_canonical), ws, lit('(')]),
               "x :- write_canonical(a+b).", OffS, _)
    -> true ; OffS = none ),
    must('write_canonical( found, at its offset', OffS, 5),

    true.

t37_where :-
    format("~n-- 6. A TERM ANSWERS *WHERE*, which a regex binding here~n"),
    format("   cannot: re_match/2 says yes or no and re_first/3 says WHAT~n"),
    format("   matched, and nothing says where. Every cocolint finding is a~n"),
    format("   file:line:col, so that is not a detail.~n"),
    findall(O, cl_match(lit(ab), "ab_ab_ab", O, _), Offsets),
    must('every match, in order', Offsets, [0, 3, 6]),

    format("~n   A WORD BOUNDARY IS A CHANGE, not a character. `halt' fires;~n"),
    format("   `ahalt' and `halted' do not. Card row H1 was this pattern once,~n"),
    format("   then a row without one: a halt at the top of a proof was SWI's,~n"),
    format("   and one inside a findall or a forall ended only that search --~n"),
    format("   a matter of NESTING, which no pattern over the text can see.~n"),
    format("   Since 3.57.0 that halt ends the process too, as SWI's, and the~n"),
    format("   row is retired.~n"),
    ( cl_match(seq([bstart, lit(halt), bend]), "x halt y", OffH, _)
    -> true ; OffH = none ),
    must('halt, at a boundary', OffH, 2),
    ( cl_match(seq([bstart, lit(halt), bend]), "ahalt halted", _, _)
    -> Bounded = fired ; Bounded = quiet ),
    must('neither ahalt nor halted', Bounded, quiet),

    true.

t37_lookahead :-
    format("~n-- 7. THE NEGATIVE LOOKAHEAD POSIX HAS NO FORM FOR~n"),
    format("   Rule P1: twenty-one prolog flags answer here -- executable,~n"),
    format("   argv, os_argv, double_quotes, text_units, since 2.0.0 bounded~n"),
    format("   and the four integer bounds, since 2.2.2 the four float flags~n"),
    format("   and the three float bounds, since 2.16.0 verbose, since 3.15.0~n"),
    format("   optimise_unify, since 3.32.0 stack_limit and since 3.71.0~n"),
    format("   exit_status -- and every other one FAILS, so a portability shim~n"),
    format("   written against another flag takes the wrong branch, silently.~n"),
    format("   The rule has to fire on every flag BUT those (one of them,~n"),
    format("   here). In a DCG the lookahead is \\+, one word; in POSIX it does~n"),
    format("   not exist and a port of it fails without saying so.~n"),
    ( cl_match(seq([lit(current_prolog_flag), ws, lit('('), ws,
                    notword(executable), oneof(abcdefghijklmnopqrstuvwxyz_)]),
               "p :- current_prolog_flag(occurs_check, B).", OffP, _)
    -> true ; OffP = none ),
    must('occurs_check is flagged', OffP, 5),
    ( cl_match(seq([lit(current_prolog_flag), ws, lit('('), ws,
                    notword(executable), oneof(abcdefghijklmnopqrstuvwxyz_)]),
               "p :- current_prolog_flag(executable, P).", _, _)
    -> Exec = flagged ; Exec = quiet ),
    must('executable is not', Exec, quiet),

    true.

t37_card :-
    format("~n-- 8. THE DIALECT CARD IS DATA, and its citations are CHECKED~n"),
    format("   tools/cocolint/traps.jsonl is the card as rows. Each one~n"),
    format("   carries the source it is claiming something about, and an~n"),
    format("   ANCHOR -- a literal substring that must appear in the cited~n"),
    format("   lines. A citation nobody checks is a citation that rots: a~n"),
    format("   line number moves and the row goes on asserting a fact about~n"),
    format("   code that is no longer there.~n"),
    read_file_to_codes('tools/cocolint/traps.jsonl', TrapCodes),
    t37_rows(TrapCodes, Rows),
    length(Rows, NRows),
    must('rows in the card', NRows, 20),
    findall(Id, ( member(R, Rows), t37_field(R, id, Id) ), Ids),
    sort(Ids, SortedIds),
    length(SortedIds, NIds),
    must('every id distinct', NIds, 20),
    %% FIVE OF THE TWENTY-ONE CARRY A PATTERN, and the gap is the point
    %% of the card: a row documents a divergence, and only some divergences
    %% are things a linter can SEE in a source file. `X3' can be matched --
    %% a predicate cocolog leaves out on purpose is right there in the text
    %% -- and `I1', which is about a cut you should not add, cannot be.
    %% (There were thirty-four rows until 2.0.0, when A2, the integer
    %% literal past 61 bits, and O1, the order of two integers past them,
    %% went with the divergences they named; and thirty-two until 2.2.0,
    %% when A3 went: it said SWI's `2 ** 10' was 1024.0, which is ISO's
    %% answer and not swipl's -- swipl 9's is the integer 1024, as
    %% cocolog's -- and since 2.2.0 the power is swipl's ar_pow() in every
    %% case. And twelve carried a pattern until 2.2.1, when A1's went: its
    %% text could not tell `log(A, B)' the function from a predicate of
    %% that name, and test/tls.pl's own log/5 drew seven findings; and
    %% thirty-one until 2.15.1, when A1 went too: every function it named
    %% as missing -- atan/2, random/1, the hyperbolic functions, popcount/1
    %% and the rest -- had been evaluable since 2.5.0, and the token
    %% benchmark, which gives the card to a model, found it telling the
    %% model to write a workaround for nothing. And thirty until 3.1.0, when W1
    %% and E1 went, two patterns with them: write_canonical/1 is swipl's,
    %% operators ignored and variables named A and _, and the reader takes
    %% every escape, backquote, digit group and radix numeral E1 named. And
    %% twenty-eight until 3.28.0, when R1 went with its pattern: retract/1
    %% answers again on backtracking, as swipl's, so the `retract(X), fail'
    %% loop it flagged takes every clause. And twenty-seven until 3.33.0, when
    %% F1 went with its pattern: format/2 lays out ~t, ~| and ~+ as swipl's,
    %% where it refused the three by name. And twenty-six until 3.52.0, when
    %% G1 went with its pattern: b_setval/2 is swipl's, its value the term
    %% itself and taken back by backtracking, where it was nb_setval/2 under
    %% another name. And twenty-five until 3.57.0, when H1 went: a halt
    %% inside a findall/3 or a forall/2 ends the process, as swipl's, where
    %% it ended only that search. And twenty-four until 3.66.0, when X2
    %% went with its pattern: a first call of open/3, read_term/2 and their
    %% kin loads library(stream), as swipl has them built in, where X2
    %% flagged every one in a file that had not loaded it. And twenty-three
    %% until 4.0.0, when N2 and N4 went: a program's own append/3, digit//1
    %% or tcp_connect/2 is the program's alone, as in swipl, where a
    %% library's clauses joined it and a loaded module's name was never
    %% called.)
    %%
    %% IT WAS SEVENTEEN, AND THE STRING TYPE TOOK TWO OF THEM. Row X1 said
    %% the string predicates did not exist and flagged every call to one;
    %% they all exist now, so the pattern went and the ROW stayed, because
    %% `"abc"' is still a code list unless a file sets `double_quotes'. Row
    %% S1 -- `format(string(S), ...)' is a domain_error -- went ENTIRELY,
    %% row and all: `string/1' is a sink now, so there was nothing left to
    %% document. A rule retiring because the thing it caught stopped being
    %% wrong is the healthiest way for a linter to shrink, and the two
    %% halves of it are worth telling apart: a row loses its PATTERN when
    %% the form stops being detectable, and loses ITSELF when the form stops
    %% being a divergence.
    %%
    %% H1 LOST ITS PATTERN BY BEING WRONG ABOUT WHERE THE TRAP WAS. It fired
    %% on every halt, saying a proof that halts exits 1 silently; the CLI
    %% reads a halt as the program's answer, so at the top of a proof it is
    %% SWI's, and the pattern flagged correct code. What was true was a halt
    %% inside a nested search, which no text pattern can see, so the row
    %% stayed and the pattern went -- and H2 came with it: under -s the file
    %% is a module whose load is muted, so SWI's older idiom,
    %% `:- initialization(main).' with a halt in main, writes nothing. The
    %% row went too at 3.57.0, when a halt in a nested search became swipl's.
    findall(P, ( member(R, Rows), t37_field(R, pattern, P) ), Pats),
    length(Pats, NPats),
    must('rows carrying an S1 pattern term', NPats, 4),
    findall(x, ( member(R, Rows), t37_field(R, cite, Cites), Cites == [] ), NoCite),
    must('rows with no citation at all', NoCite, []),

    true.

t37_running :-
    format("~n-- 9. RUNNING IT FOR REAL~n"),
    format("   This lesson loaded the reader and the rules and called them~n"),
    format("   directly, which needs nothing generated. The COLLISION rules~n"),
    format("   -- N1, N3, N5 -- need a blocklist extracted from this~n"),
    format("   checkout, and lint.sh makes one for you:~n"),
    format("~n       sh tools/cocolint/lint.sh myprogram.pl~n~n"),
    format("   It exits 1 if there is a HARD finding: `cocolog run FILE GOAL'~n"),
    format("   exits 1 when the goal FAILS, so cl_lint/1 simply fails and~n"),
    format("   needs no halt. halt(1) at the top of the goal would say the~n"),
    format("   same -- there it is SWI's halt; see section 6 for where not.~n"),
    ( exists_file('tools/cocolint/blocklist.pl') -> Index = built ; Index = absent ),
    show('the generated blocklist is', Index),
    (   Index == built
    ->  format("   It is here, so the collision rules would run.~n")
    ;   format("   It is not here. That is not a failure: it is generated,~n"),
        format("   it is gitignored, and lint.sh builds it on first use.~n")
    ),

    format("~n-- what this lesson did NOT do~n"),
    format("   It never ran your program. cocolint reads source and a~n"),
    format("   blocklist; it does not prove a goal, and it says nothing~n"),
    format("   about a name it has no evidence for. The other half is the~n"),
    format("   collision ORACLE in oracle.pl, which asks the running store~n"),
    format("   instead -- and catches what a blocklist cannot. Neither~n"),
    format("   mechanism is sound alone: the oracle calls a loaded module's~n"),
    format("   name, or a construct's, your own while its clauses are dead.~n"),
    format("   (Through 3.0.4 it missed 110 of 112 of the engine's own C names~n"),
    format("   that way; since 3.1.0 a program file takes a non-ISO one over~n"),
    format("   -- the oracle's answer is the truth -- and the load refuses an~n"),
    format("   ISO one's, loudly.)~n").

%% ---- reading the card ------------------------------------------------
%%
%% JSON LINES: one document per line, so the file is split first and each
%% line parsed on its own. ONCE/1 IS NOT OPTIONAL AROUND json_parse/2: it is
%% documented `is det' and is not -- any document containing true, false or
%% null leaves a choice point whose second solution THROWS -- so a findall
%% over it without once/1 throws rather than answering.
t37_rows([], []) :- !.
t37_rows(Codes, Rows) :-
    t37_lines(Codes, Lines),
    findall(T, ( member(L, Lines), L \== [], once(json_parse(L, T)) ), Rows).

t37_lines([], []) :- !.
t37_lines(Codes, Lines) :- t37_lines_(Codes, [], Lines).
t37_lines_([], Acc, Out) :-
    !, ( Acc == [] -> Out = [] ; reverse(Acc, L), Out = [L] ).
t37_lines_([10|T], Acc, [L|Rest]) :-
    !, reverse(Acc, L), t37_lines_(T, [], Rest).
t37_lines_([C|T], Acc, Out) :- t37_lines_(T, [C|Acc], Out).

%% library(json) answers an object as json(Pairs), and a pair as Key-Value.
t37_field(json(Pairs), Key, Value) :- memberchk(Key-Value, Pairs).

%% ---- the two helpers every lesson repeats ----------------------------
%% Duplicated at the foot of every tutorial on purpose: one you can copy
%% anywhere and run is worth six repeated lines, and one that needs a support
%% file beside it stops working the moment it moves.

show(Label, Value) :- format("   ~w = ~q~n", [Label, Value]).

must(Label, Got, Want) :-
    (   Got == Want
    ->  format("   ~w = ~q~n", [Label, Got])
    ;   format("   ~w = ~q  BUT THIS LESSON SAYS ~q~n", [Label, Got, Want]),
        fail
    ).

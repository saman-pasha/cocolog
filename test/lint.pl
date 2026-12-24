%% cocolint over the calibration corpus, and the two rewrites it stands on.
%%
%% THE LINTER IS COCOLOG. tools/cocolint/clauses.pl and lint.pl are the whole
%% of it; the Python they replaced is gone, and with it the differential check
%% that proved the rewrite faithful. WHAT REPLACED THAT CHECK IS TWO FIXTURES
%% AND A PROBE, and the trade is worth naming: a second implementation catches
%% a regression by disagreeing, which is powerful and goes stale the moment
%% nobody maintains it; a fixture catches one by being SPECIFIC about cases
%% that actually broke something, and the store probe checks against the
%% interpreter itself, which is better ground truth than any second reader.
%%
%% Five things are checked, in cost order:
%%
%%   1. the dialect card's citations still point at the code they claim
%%   2. the retrieval index's paths and anchors resolve
%%   3. clauses.pl reads selftest/reader.pl into exactly reader.expected --
%%      every shape that has ever fooled a clause reader here
%%   3b. what card row E1 flagged reads, and lints clean: the escapes, the
%%      backquotes, the digit groups and the radix numerals swipl reads
%%      (the row retired at 3.1.0, when the reader took them)
%%   3c. a stream call with no library loaded is no finding: card row X2
%%      retired at 3.66.0, when a first call began loading library(stream)
%%   3d. an acknowledgement covers its own line, or the next when it stands
%%      alone; one with no reason, or whose finding has gone, is a U1
%%   3e. a program's definition of a taken name is no finding (4.0.0), but
%%      one that joins a library file's clauses (N1) or that a module/2 file
%%      does not export (N5)
%%   3g. a file is linted with the files it includes, as one unit: each
%%      finding at its own file and line, the imports shared both ways, a
%%      listed included file linted once, no C2 between them
%%   3f. auto mode reads git, in a fixture repository of its own: --auto
%%      lints the working tree, --staged the index after the file on disk
%%      is clean, --quiet is silent with nothing staged, and a .cicili and
%%      a vendored .pl are named rather than passed
%%   4. every rule still fires on selftest/traps.pl, its acknowledgements
%%      ignored, and the file lints clean with them read
%%   5. the whole tree lints clean, and the blocklist still matches what the
%%      running store says
%%
%%   6. what the build emitted for a Mac alone compiles too, over stand-ins for
%%      its headers (tools/cc/mac-parts.sh, 4.9.0)
%%
%% A FINDING IN 5 IS A LINTER BUG OR A DEFECT IN THE TREE, and neither is
%% pinned: the corpus is every Prolog file the repository holds, and the
%% findings it is held to are none. A form a file commits on purpose -- a
%% lesson that teaches a trap by walking into it -- carries an
%% acknowledgement where it stands, `% cocolint: ID -- why', which the
%% linter reads and U1 keeps honest.
%%
%%     cocolog -s test/lint.pl        from the checkout root
%%
%% The linter's own entry points are tools/cocolint/tool.sh and lint.sh, and
%% this case drives them as the .sh did -- they are the tool under test, not
%% the harness.

:- use_module('test/prelude.pl').

main :-
    ( exists_file('tools/cocolint/lint.pl') -> true ; skip('no tools/cocolint') ),
    Agent = 'tools/cocolint',
    the_card(Agent), the_verdicts(Agent), the_index(Agent), the_mac_parts,
    shl([ 'sh ', Agent, '/tool.sh build >/dev/null 2>&1 || echo BUILD-FAILED' ]),
    ( sh_exit('sh tools/cocolint/tool.sh build >/dev/null 2>&1', 0) -> true ; skip('blocklist would not build') ),
    ( sh_exit('sh tools/cocolint/tool.sh card --facts >/dev/null 2>&1', 0) -> true ; skip('traps.pl would not build') ),
    the_reader(Agent), the_escapes(Agent), the_lifts(Agent), the_acks(Agent),
    the_taken_names(Agent),
    the_includes(Agent),
    the_auto(Agent),
    the_findings(Agent),
    checks_done.

%% A FAULT IN A PART THAT ONLY A MAC COMPILES is met by whoever builds there next, and
%% three releases' worth of Macs met two (tools/cc/mac-parts.sh says which). On a Mac
%% the build is the check.
the_mac_parts :-
    section('the parts that only a Mac compiles'),
    sh_exit('case $(uname -s) in Darwin) exit 2;; esac; sh tools/cc/mac-parts.sh > /dev/null 2>&1', Rc),
    (   Rc =:= 2
    ->  format("   (skipped: a Mac, no clang, or nothing emitted -- make)~n", [])
    ;   shell('sh tools/cc/mac-parts.sh 2>&1 | head -n 5', Said, _),
        check('compile, over stand-ins for its headers', Rc-Said, 0-'')
    ).

%% ---- 1. the dialect card's citations -------------------------------------
the_card(Agent) :-
    section('the dialect card''s citations'),
    sh_join(['sh ', Agent, '/tool.sh card --check 2>&1'], Cmd),
    shell(Cmd, Out, Rc),
    indented(Out),
    check('the dialect card cites code that is still there, told from its namesakes', Rc, 0).

indented(Text) :-
    atom_codes(Text, Cs), codes_lines(Cs, Ls),
    forall(member(L, Ls), ( atom_codes(A, L), format("  ~w~n", [A]) )).

%% ---- 1b. and the three verdicts the checker can reach --------------------
%%
%% THE ACCEPTING CASE IS THE ONE WORTH PINNING. card.pl takes a moved anchor
%% on trust when the anchor is UNIQUE in its file -- the range was never
%% distinguishing anything there, so the code moving is a fact about the code
%% and not a defect in the card. That is a deliberate loosening, and a
%% loosening nobody tests is one that quietly becomes "never fails".
%%
%% All three verdicts run against a COPY of traps.jsonl with one cite broken
%% each way, through $COCOLOG_TRAPS; the real card is never written to. The
%% breakages are chosen for what they prove: N1's anchor occurs ONCE in
%% lib/kb-consult.cicili (drift -- accepted), X1's `coco_str' occurs thirty
%% times in lib/term.cicili (ambiguous -- refused, because the range is the
%% only thing choosing between them; it was W1's `coco_bi_write_canonical' in
%% lib/solve.cicili, a builtin row and a definition, until 2.16.1 split the
%% engine into seven files and put the definition in lib/solve-db.cicili, W1's
%% `coco_write_canonical' in lib/syntax.cicili, a declaration and a
%% definition, until 2.2.5 moved the cite to where write_canonical/1 picks
%% its mode, and A2's `coco_new_int' until 2.0.0 retired that row), and an
%% anchor nobody wrote is gone (refused; that row needs rereading, not
%% renumbering).
%%
%% THE EDITS NAME A ROW AND A FILE, NOT A LINE RANGE, and that is not
%% tidiness: written with the ranges in them they broke the first time the
%% engine moved, which is the exact failure the checker under test exists to
%% absorb. A test for a drift detector must not itself drift.
the_verdicts(Agent) :-
    section('the three verdicts the checker can reach'),
    scratch(V),
    sh_join([Agent, '/traps.jsonl'], Traps),
    read_file_to_codes(Traps, Cs), codes_lines(Cs, Lines),
    vcase(Agent, V, drift, Lines, '"id": "N1"', '"lib/kb-consult.cicili:[0-9-]*"', '"lib/kb-consult.cicili:1-5"', 0, 'unique anchor, accepted'),
    vcase(Agent, V, ambiguous, Lines, '"id": "X1"', '"lib/term.cicili:[0-9-]*"', '"lib/term.cicili:1-5"', 1, 'the range is what picks the site'),
    %% The anchor this one breaks used to be `unsupported directive: %s/%u',
    %% which is not in the engine any more -- a directive is a goal now. Any
    %% anchor that really exists does the job; this is S2's.
    vcase(Agent, V, gone, Lines, '', 'set_prolog_flag: double_quotes takes', 'NO SUCH ANCHOR HERE', 1, 'is GONE from'),
    shl(['rm -rf ', V]).

%% one broken copy of the card: the rows matching RowPat get Pat replaced by
%% With (every row when RowPat is ''), then card --check over the copy must
%% exit WantRc and say WantText
vcase(Agent, V, Name, Lines, RowPat, Pat, With, WantRc, WantText) :-
    findall(L2, ( member(L, Lines), atom_codes(LA, L),
                  ( ( RowPat == '' ; sub_atom(LA, _, _, _, RowPat) ) -> re_replace_atom(Pat, With, LA, L2) ; L2 = LA ) ), Edited),
    atom_concat(V, '/traps.jsonl', Copy), fixture(Copy, Edited),
    sh_join(['COCOLOG_TRAPS=', Copy, ' sh ', Agent, '/tool.sh card --check 2>&1'], Cmd),
    shell(Cmd, Out, Rc),
    sh_join(['cites: ', Name, ' exits ', WantRc], L1), check(L1, Rc, WantRc),
    sh_join(['cites: ', Name, ' says so'], L2), has(L2, WantText, Out).

%% ---- 2. the retrieval index ----------------------------------------------
the_index(Agent) :-
    section('the retrieval index'),
    sh_join(['sh ', Agent, '/tool.sh index --check --no-run 2>&1'], Cmd),
    shell(Cmd, Out, Rc),
    indented(Out),
    check('the retrieval index names paths and anchors that resolve', Rc, 0),
    %% AND IT SAYS NOTHING SOFT. A `thin' library documents almost none of
    %% its heads and an `unrouted' one no topic reaches; both are reports and
    %% not failures of the index, and both are defects of the tree, which
    %% has none (2.2.1: four library programs whose headers named nothing,
    %% and library(cowork), which no row named).
    atom_codes(Out, OCs), codes_lines(OCs, OLs),
    findall(N, ( member(L, OLs), atom_codes(N, L),
                 ( sub_atom(N, 0, _, _, 'thin') ; sub_atom(N, 0, _, _, 'unrouted') ) ), Soft),
    check('and reports no library thin or unrouted', Soft, []).

%% ---- 3. the reader reads its fixture exactly ------------------------------
%%
%% EVERY SHAPE THAT HAS EVER FOOLED A CLAUSE READER HERE, with the answer
%% checked in: DCG heads at arity+2, a pushback head, the 0'c literal that is
%% four characters and not three, a prefix directive taking its argument
%% without parentheses, a `.' after a digit, a Module:Head clause, a quoted
%% head with a doubled quote, a `.' inside a quoted atom, commas inside
%% nesting, a /* */ spanning clauses, and a final clause with no `.' at all.
the_reader(Agent) :-
    section('the reader reads its fixture exactly'),
    scratch(T),
    atom_concat(T, '/files', RT),
    sh_join([Agent, '/selftest/reader.pl'], RF), fixture(RT, [RF]),
    cocolog(C),
    sh_join(['COCO_CC_BATCH= COCO_CC_FILES=', RT, ' ', C, ' --local run ', Agent, '/clauses.pl cc_dump 2>&1 | sed "s|^', Agent, '/selftest/||"'], Cmd),
    shell(Cmd, Got, _),
    sh_join([Agent, '/selftest/reader.expected'], EF), read_file_to_codes(EF, ECs),
    codes_lines(ECs, ELines),
    findall(L, ( member(L, ELines), L \== [], L \= [0'#|_] ), Kept),
    codes_lines(WantCs, Kept), atom_codes(Want, WantCs),
    (   Got == Want
    ->  atom_codes(Got, GCs), re_lines('.', GCs, GL), length(GL, N),
        format("  reader: ~w clauses of selftest/reader.pl, exactly as pinned~n", [N]),
        check('clauses.pl reads its own fixture the way it is pinned', same, same)
    ;   atom_concat(T, '/want', WF), atom_codes(Want, WCs), write_file_from_codes(WF, WCs),
        atom_concat(T, '/got', GF), atom_codes(Got, GCs2), write_file_from_codes(GF, GCs2),
        format("  reader: DIFFERS from selftest/reader.expected (expected < , got > ):~n", []),
        shl(['diff ', WF, ' ', GF, ' | sed ''s/^/    /'' || true']),
        check('clauses.pl reads its own fixture the way it is pinned', differs, same)
    ),
    shl(['rm -rf ', T]).

%% ---- 3b. what E1 flagged reads, and lints clean ---------------------------
%%
%% CARD ROW E1 SAID the reader refused `\xHH\', `\NNN\', `\uXXXX', `\e',
%% `\s', backquotes, `16'FF' and `1_000_000', each a syntax error that
%% refused the whole file. The reader takes all of them since 3.1.0, as
%% swipl's does, and the row is retired: a file of every one READS -- the
%% answers are swipl's -- and draws no finding. The file is written with ~c
%% for its backslashes, quote and backquotes, so that what it holds is plain
%% to read here.
the_escapes(Agent) :-
    section('what card row E1 flagged reads, and lints clean'),
    scratch(T), shl(['mkdir -p ', T]),
    sh_join([T, '/escapes.pl'], F),
    findall(Line, ( member(Fmt-Args, [ "go :- atom_codes(A, \"~cx41~c~c101~c~cu00e9~ce~cs\"), atom_codes(A, C),~n"-[92, 92, 92, 92, 92, 92, 92],
                                       "      X = 16~cff, Y = 1_000_000, Z = ~cab~c,~n"-[39, 96, 96],
                                       "      write(C-X-Y-Z), nl.~n"-[] ] ),
                    format(atom(Line), Fmt, Args) ), Lines),
    atomic_list_concat(Lines, '', Text), atom_codes(Text, TCs), write_file_from_codes(F, TCs),
    sh_join(['--local run ', F, ' go 2>&1'], RunArgs), cocolog_run(RunArgs, Ran, _),
    check('the reader takes every form the row named, to swipl''s answers', Ran, '[65,65,233,27,32]-255-1000000-[97,98]'),
    sh_join(['sh ', Agent, '/lint.sh ', F, ' 2>&1'], Cmd), shell(Cmd, Out, _),
    atom_codes(Out, OCs), codes_lines(OCs, OLines),
    findall(LA, ( member(L, OLines), atom_codes(LA, L), re_match('^[^ :]+:[0-9]+:[0-9]+ (HARD|WARN) ', LA) ), Got),
    check('...and draws no finding', Got, []),
    shl(['rm -rf ', T]).

%% ---- 3c. a stream call with no library loaded is no finding --------------
%%
%% X2 ("the engine has no stream layer") left the card at 3.66.0, when a
%% first call of open/3 began loading library(stream) by itself, as swipl's
%% autoloader loads a library (lib/library.cicili, `lb_autoload'). Through
%% 3.65.0 this section held its lifts: a session loop's test for the message
%% `close(Code, Why)' was a HARD finding unless the file loaded
%% library(stream) or library(websocket). Now a file that loads neither and
%% calls open/3, close/1 and current_output/1 draws no finding at all, and
%% its only import is written in a comment.
the_lifts(Agent) :-
    section('a stream call with no library loaded is no finding (X2 retired at 3.66.0)'),
    scratch(T), shl(['mkdir -p ', T]),
    atom_concat(T, '/bare.pl', F),
    fixture(F, ['% use_module(library(stream)) is not loaded here',
                'ended(M) :- M = close(_, _).',
                'copy(F, T) :- open(F, read, S), read_term(S, T, []), close(S), current_output(O), nl(O).']),
    sh_join(['sh ', Agent, '/lint.sh ', F, ' 2>&1'], Cmd), shell(Cmd, Out, _),
    atom_codes(Out, OCs), codes_lines(OCs, OLines),
    findall(LA, ( member(L, OLines), atom_codes(LA, L), re_match('^[^ :]+:[0-9]+:[0-9]+ (HARD|WARN) ', LA) ), Got),
    check('open/3, close/1 and current_output/1 with no import draw no finding', Got, []),
    shl(['rm -rf ', T]).

%% ---- 3d. an acknowledgement, and U1 ----------------------------------------
%%
%% AN ACKNOWLEDGEMENT IS A RULE LEAVING CODE ALONE ON THE CODE'S OWN WORD,
%% and the five ways it can go are written here, each with ~c for the `%' of
%% the comment so that this file says nothing the linter would read as one:
%% after the code on its line (covered), alone on the line before (covered),
%% two IDs in one (both covered), one with no reason after `--' (not
%% covered, and a U1), and one whose finding is not on its line (a U1, the
%% stale kind). Under COCO_LINT_NO_ACK=1 none is read, and every one is back.
the_acks(Agent) :-
    section('an acknowledgement covers its line or the next, and U1 reports one that excuses nothing'),
    scratch(T), shl(['mkdir -p ', T]),
    sh_join([T, '/acks.pl'], F),
    findall(Line, ( member(Fmt-Args, [ "a :- current_prolog_flag(occurs_check, k).   ~c cocolint: P1 -- shown on purpose~n"-[37],
                                       "~c cocolint: P1 -- shown on purpose~n"-[37],
                                       "b :- current_prolog_flag(occurs_check, k).~n"-[],
                                       % cocolint: L1 -- the fixture's text, which is to be found
                                       "c :- current_prolog_flag(occurs_check, k), '[|]' = k.   ~c cocolint: P1, L1 -- both~n"-[37],
                                       "d :- current_prolog_flag(occurs_check, k).   ~c cocolint: P1~n"-[37],
                                       "e :- true.   ~c cocolint: P1 -- nothing here~n"-[37] ] ),
                    format(atom(Line), Fmt, Args) ), Lines),
    atomic_list_concat(Lines, '', Text), atom_codes(Text, TCs), write_file_from_codes(F, TCs),
    findall(Env-Got, ( member(Env, ['', 'COCO_LINT_NO_ACK=1 ']),
                       sh_join([Env, 'sh ', Agent, '/lint.sh ', F, ' 2>&1'], Cmd), shell(Cmd, Out, _),
                       atom_codes(Out, OCs), codes_lines(OCs, OLines),
                       findall(LC, ( member(L, OLines), atom_codes(LA, L),
                                     re_match('^[^ :]+:[0-9]+:[0-9]+ (HARD|WARN) ', LA),
                                     re_replace_atom('^[^ :]+:([0-9]+:[0-9]+) (HARD|WARN) ([A-Z0-9]+) (\\[([A-Z0-9]+)\\] )?.*', '\\1 \\3\\5', LA, LC) ), Got) ),
            [_-Read, _-Ignored]),
    check('read: what is not acknowledged, and a U1 for each that excuses nothing (line:col rule)', Read,
          ['5:6 S1P1', '5:46 U1', '6:14 U1']),
    check('ignored: every finding is back, and no U1', Ignored,
          ['1:6 S1P1', '3:6 S1P1', '4:6 S1P1', '4:44 S1L1', '5:6 S1P1']),
    shl(['rm -rf ', T]).

%% ---- 3e. a program's definition of a name that is taken --------------------
%%
%% SINCE 4.0.0 IT IS THE PROGRAM'S ALONE, as swipl's is: a name of swipl's
%% libraries, one of a library preloaded at every start-up (library(async)'s
%% go/1, library(print_message)'s print_message/2) and one of a loaded object
%% (library(tcp)'s) draw no finding. What still does: a name of a library
%% file with no module/2, whose clauses the program's join (N1), and, in a
%% file with module/2, a name it does not export, which every file of the
%% program then calls here (N5). Through 3.93.3 each of the first line's
%% was an N1 or an N2.
the_taken_names(Agent) :-
    section('what a definition of a taken name draws'),
    scratch(T), shl(['mkdir -p ', T]),
    forall(member(Base-Lines-Want-Name,
                  [ free-[ 'print_message(_, _).', 'go(_).', 'sumlist(_, 0).', 'digit(D) --> [D].',
                           ':- use_module(library(tcp)).', 'tcp_connect(_, _).' ]-[]
                    -'print_message/2, go/1, sumlist/2, digit//1 and tcp_connect/2 of a program''s own: nothing',
                    joins-[ ':- use_module(library(json)).', 'json_parse(_, _).', 'json_ws --> [].', 'json_mine(1).' ]
                      -['2:1 HARD N1', '3:1 HARD N1']
                    -'a name of library(json), whose file has no module/2: N1, a grammar''s head at arity + 2',
                    mod-[ ':- module(shop, [total/2, last/2, pair//1]).', 'total(_, 0).', 'append(_, _, _).',
                          'last(_, _).', 'format(_, _).', 'pair(_) --> [].', 'shop_own(1).' ]
                      -['3:1 WARN N5', '5:1 WARN N5']
                    -'a module''s append/3 and format/2, which it does not export: N5; the names it exports none' ]),
           ( sh_join([T, '/', Base, '.pl'], F), fixture(F, Lines),
             sh_join(['sh ', Agent, '/lint.sh ', F, ' 2>&1'], Cmd), shell(Cmd, Out, _),
             atom_codes(Out, OCs), codes_lines(OCs, OLines),
             findall(LN, ( member(L, OLines), atom_codes(LA, L),
                           re_match('^[^ :]+:[0-9]+:[0-9]+ (HARD|WARN) N[0-9] ', LA),
                           re_replace_atom('^[^ :]+:([0-9]+:[0-9]+ [A-Z]+ N[0-9]) .*', '\\1', LA, LN) ), Got),
             check(Name, Got, Want) )),
    sh_join(['sh ', Agent, '/lint.sh library/async.pl library/print_message.pl 2>&1'], Cmd2),
    shell(Cmd2, Out2, _),
    ( sub_atom(Out2, _, _, _, 'cocolint: 0 HARD, 0 WARN') -> Clean2 = yes ; Clean2 = Out2 ),
    check('library(async) and library(print_message) lint clean on their own heads', Clean2, yes),
    shl(['rm -rf ', T]).

%% ---- 3g. includes: a file and the files it includes are one unit ----------
%%
%% AN INCLUDED FILE IS READ WHERE ITS INCLUDE STANDS (3.13.1), by the engine
%% and by swipl, so the linter lints it as part of the file that includes
%% it: its findings at its own lines, with the imports of the whole unit --
%% an includer's library(json) makes an included clause of json_parse/2 one
%% that joins the library's (N1), and an included file's import does the
%% includer's (through 3.65.0 the witness was X2's close/2, the trap a
%% library(stream) import lifted, retired in 3.66.0, and through 3.93.3
%% library(stream)'s is_stream/1, the program's alone since) -- found
%% beside the includer, at any depth, each file once; a file another of
%% the run includes is linted only as part of it; two that include each
%% other are both linted; a vendored file is not read; and one name in two
%% files of a unit is no C2.
the_includes(Agent) :-
    section('a file is linted with the files it includes, as one unit'),
    scratch(T), shl(['mkdir -p ', T]),
    sh_join([T, '/'], P),
    forall(member(N-Ls, [ i_top-[':- use_module(library(json)).', ':- include(i_part).'],
                          i_part-['json_parse(x, y).', ':- include(i_deep).'],
                          i_deep-['json_atom(x, y).'],
                          i_up-[':- include(i_lib).', 'json_parse(x, z).'],
                          i_lib-[':- use_module(library(json)).'],
                          i_self-['s(1).', ':- include(i_self).', ':- include(_).'],
                          i_a-[':- include(i_b).', 'a(1).'],
                          i_b-[':- include(i_a).', 'b(1).'],
                          i_vend-[':- include(''lib/swipl/pairs.pl'').'],
                          i_c2-[':- include(i_c2b).', 'k(1).'],
                          i_c2b-['k(2).'] ]),
           ( sh_join([P, N, '.pl'], F), fixture(F, Ls) )),
    findall(Name-Got,
            ( member(Name-Fs, [ top-[i_top], part-[i_part], up-[i_up], both-[i_part, i_top],
                                self-[i_self], cycle-[i_a, i_b], vend-[i_vend] ]),
              findall(A, ( member(F0, Fs), sh_join([P, F0, '.pl'], A) ), As),
              inc_lint(Agent, As, '', Got) ),
            Got1),
    check('each finding at its own file and line, the imports shared both ways, each file once (findings, files)',
          Got1,
          [top-(['i_part.pl:1 N1', 'i_deep.pl:1 N1']-3), part-([]-2),
           up-(['i_up.pl:2 N1']-2), both-(['i_part.pl:1 N1', 'i_deep.pl:1 N1']-3),
           self-([]-1), cycle-([]-2), vend-([]-1)]),
    sh_join([P, 'i_c2.pl'], C2F),
    inc_lint(Agent, [C2F], 'COCO_LINT_MANIFEST=1 ', Got2),
    check('one name in a file and its include is no C2', Got2, []-2),
    shl(['rm -rf ', T]).

%% the findings of a lint over Files, `base:line RULE', and the files it read
inc_lint(Agent, Files, Env, Lines-NF) :-
    atomic_list_concat(Files, ' ', FA),
    sh_join([Env, 'sh ', Agent, '/lint.sh ', FA, ' 2>&1'], Cmd), shell(Cmd, Out, _),
    atom_codes(Out, OCs), codes_lines(OCs, OLines),
    findall(R, ( member(L, OLines), atom_codes(LA, L),
                 re_match('^[^ ]+:[0-9]+:[0-9]+ (HARD|WARN) ', LA),
                 re_replace_atom('^([^ ]+):([0-9]+):[0-9]+ [A-Z]+ (S1 \\[[A-Z0-9]+\\]|[A-Z0-9]+).*',
                                 '\\1:\\2 \\3', LA, R0),
                 inc_base(R0, R) ), Lines),
    (   member(L, OLines), atom_codes(LA, L),
        re_match('^cocolint: [0-9]+ HARD, [0-9]+ WARN over [0-9]+ file', LA)
    ->  re_replace_atom('^.* over ([0-9]+) file.*', '\\1', LA, NA), atom_number(NA, NF)
    ;   NF = none
    ).

inc_base(R, B) :-
    (   sub_atom(R, Bf, 1, _, '/'), \+ ( sub_atom(R, B2, 1, _, '/'), B2 > Bf )
    ->  Bf1 is Bf + 1, sub_atom(R, Bf1, _, 0, B)
    ;   B = R
    ).

%% ---- 3f. auto mode: the changes, not a file list -------------------------
%%
%% THE SUITE OWNS A REPOSITORY OF ITS OWN for this, because --auto reads git
%% and a test that changed this checkout would be testing the developer's
%% working tree. --repo DIR points the scan at the fixture; the linter, its
%% blocklist and its traps remain this checkout's. The two checks worth the
%% fixture are the ones a shell implementation gets wrong: --staged must read
%% the INDEX after the working file is clean, and --auto must read the
%% working tree, not the index. A .cicili and a vendored .pl are named and do
%% not fail the run; silence would make a module look checked.
the_auto(Agent) :-
    section('auto mode: changes, not a file list'),
    scratch(S),
    git_at(S, 'init -q'),
    git_at(S, 'config user.email cocolint@example.invalid'),
    git_at(S, 'config user.name cocolint'),
    auto_at(S, 'a.pl', A1),
    fixture(A1, ['good(a).']),
    git_at(S, 'add a.pl'),
    git_at(S, '-c commit.gpgsign=false commit -qm one'),
    lint_at(Agent, S, '--auto', Out1, Rc1),
    check('a clean repository has nothing to lint', Rc1, 0),
    has('...and says so', 'no changed .pl file', Out1),
    auto_at(S, 'bad.pl', B1),
    fixture(B1, ['bad :- current_prolog_flag(occurs_check, k).']),
    lint_at(Agent, S, '--auto', Out2, Rc2),
    check('an untracked .pl is linted', Rc2, 1),
    has('...and the finding names it', 'bad.pl', Out2),
    has('...and names the rule', 'HARD S1 [P1]', Out2),
    git_at(S, 'add bad.pl'),
    lint_at(Agent, S, '--staged', Out3, Rc3),
    check('--staged lints the index', Rc3, 1),
    has('...and the finding names it', 'bad.pl', Out3),
    fixture(B1, ['bad(x).']),
    lint_at(Agent, S, '--staged', _Out4, Rc4),
    check('--staged checks the staged content, not the file on disk', Rc4, 1),
    lint_at(Agent, S, '--auto', _Out5, Rc5),
    check('...while --auto checks the working tree', Rc5, 0),
    git_at(S, 'reset -q'),
    lint_at(Agent, S, '--staged --quiet', Out6, Rc6),
    check('--quiet leaves a commit with no staged .pl silent', Rc6-Out6, 0-''),
    auto_at(S, 'm.cicili', M1),
    fixture(M1, ['x.']),
    lint_at(Agent, S, '--auto', Out7, Rc7),
    check('a changed module does not fail the run', Rc7, 0),
    has('...and is named as not linted', 'Cicili, not Prolog', Out7),
    auto_at(S, 'lib', L1),
    make_directory(L1),
    auto_at(S, 'lib/swipl', W1),
    make_directory(W1),
    auto_at(S, 'lib/swipl/v.pl', V1),
    fixture(V1, ['vendor(a).']),
    lint_at(Agent, S, '--auto', Out8, Rc8),
    check('a vendored file does not fail the run', Rc8, 0),
    has('...and is named vendored', 'vendored, not read', Out8),
    shl(['rm -rf ', S]).

git_at(Dir, Args) :-
    sh_join(['git -C ', Dir, ' ', Args, ' >/dev/null 2>&1'], Cmd),
    shell(Cmd, _, 0).

lint_at(Agent, Repo, Flags, Out, Rc) :-
    sh_join(['sh ', Agent, '/lint.sh ', Flags, ' --repo ', Repo, ' 2>&1'], Cmd),
    shell(Cmd, Out, Rc).

auto_at(Dir, Rel, Path) :-
    atom_concat(Dir, '/', D),
    atom_concat(D, Rel, Path).

%% ---- 5. the whole tree, 4. every rule fires, and the probe ----------------
the_findings(Agent) :-
    section('the findings over the whole tree'),
    lint_corpus(Corpus), length(Corpus, NFiles),
    atomic_list_concat(Corpus, ' ', CorpusText),
    %% FIVE MINUTES, NOT THE TWO shell/3 GIVES, because this step reads the
    %% whole tree and the tree grows with every sample a large program takes.
    %% It ran PAST two minutes unnoticed for a stretch of versions -- 243 s on
    %% 1.8.31, 160 s on 1.8.32 -- and a step that times out hands back an
    %% empty output, which this case would read as a clean tree: the summary
    %% line is asked for below, and an empty output has none. The linter's
    %% own two fixes took the old corpus to 75 s; the whole tree, three
    %% hundred files, is 55 s on 2.2.1.
    sh_join(['sh ', Agent, '/lint.sh ', CorpusText, ' 2>&1'], LintCmd), shell(LintCmd, Out, _, 300000),
    sh_join(['COCO_LINT_NO_ACK=1 sh ', Agent, '/lint.sh ', Agent, '/selftest/traps.pl 2>&1'], SelfCmd), shell(SelfCmd, Self, _),
    sh_join(['sh ', Agent, '/lint.sh ', Agent, '/selftest/traps.pl 2>&1'], AckCmd), shell(AckCmd, Acked, _),
    atom_codes(Out, OCs), codes_lines(OCs, OLines),
    findall(G, ( member(L, OLines), atom_codes(LA, L),
                 re_match('^[^ :]+:[0-9]+:[0-9]+ (HARD|WARN) [A-Z0-9]+', LA),
                 re_replace_atom('^([^ :]+):[0-9]+:[0-9]+ (HARD|WARN) ([A-Z0-9]+) (\\[[A-Z0-9]+\\] )?.*', '\\1 \\2 \\3 \\4', LA, G0),
                 re_replace_atom(' *$', '', G0, G) ), Got0),
    msort(Got0, Got),
    forall(( member(L, OLines), atom_codes(LA, L), re_match('HARD|WARN', LA), \+ re_match('^ ', LA) ),
           ( atom_codes(LA2, L), format("  ~w~n", [LA2]) )),
    %% ---- every rule still FIRES ----
    %%
    %% A CORPUS OF CORRECT CODE CANNOT SHOW THAT A RULE WORKS, only that it
    %% does not misfire -- so a rule whose pattern has quietly stopped
    %% matching is invisible above. selftest/traps.pl walks into every
    %% divergence on purpose, and this asserts each one is still caught --
    %% with its acknowledgements IGNORED, for each of its lines carries one.
    atom_codes(Self, SCs), codes_lines(SCs, SLines),
    findall(R, ( member(L, SLines), atom_codes(LA, L),
                 re_match('^[^ ]+ (HARD|WARN) [A-Z0-9]+', LA),
                 re_replace_atom('^[^ ]+ (HARD|WARN) ([A-Z0-9]+) (\\[[A-Z0-9]+\\])?.*', '\\2 \\3', LA, R0),
                 re_replace_atom(' *$', '', R0, R) ), Fired0),
    length(Fired0, NSelf),
    sort(Fired0, Fired),
    sh_join(['sh ', Agent, '/tool.sh card --patterns'], PatCmd), shell(PatCmd, Pats, _),
    atom_codes(Pats, PCs), codes_lines(PCs, PLines),
    findall(W, ( member(L, PLines), L \== [], atom_codes(LA, L), atomic_list_concat(Parts, ' ', LA), Parts = [First|_], sh_join(['S1 [', First, ']'], W) ), PatWants),
    %% D1 IS NOT IN THIS LIST ANY MORE. The rule retired with the divergence
    %% it named: a directive is a goal now, and an unsupported one is
    %% reported at load time rather than aborting the consult. What was left
    %% of that row, D2 -- `:- table p/1.' -- went with tabling (5.1.0).
    %% NOR IS RULE A1 (2.0.0), with the silent wrap at 2^60 it warned of:
    %% integers are 64 bits and a result past them raises; nor the card's
    %% trap A1's pattern (2.2.1), which could not tell `log(A, B)' from a
    %% predicate of that name -- the row is a prompt now.
    %% (N2 went with its trap at 4.0.0; N5, a module/2 file's, is
    %% the_taken_names/1's)
    append(['N1', 'N3', 'T1', 'Z1 [Z1]'], PatWants, Want0), sort(Want0, Want),
    findall(R, ( member(R, Want), \+ memberchk(R, Fired) ), Missing),
    the_probe(Agent, Probe),
    length(Want, NRules),
    ( Missing == [] -> format("all ~w rules fired on selftest/traps.pl~n", [NRules]) ; format("these rules did not fire on selftest/traps.pl: ~w~n", [Missing]) ),
    check('every rule still fires on selftest/traps.pl, its acknowledgements ignored', Missing, []),
    %% AND WITH THEM READ THE FIXTURE IS CLEAN, every finding acknowledged and
    %% every acknowledgement used: a stale one would be a U1 here.
    atom_codes(Acked, ACs), codes_lines(ACs, ALines),
    findall(A, ( member(L, ALines), atom_codes(A, L), re_match('^[^ ]+ (HARD|WARN) ', A) ), AckedFindings),
    atomic_list_concat(['0 HARD, 0 WARN over 1 file(s), ', NSelf, ' acknowledged'], AckWant),
    ( sub_atom(Acked, _, _, _, AckWant) -> AckSays = AckWant ; AckSays = Acked ),
    check('and with them read it is clean, every acknowledgement used', AckedFindings-AckSays, []-AckWant),
    format("probe: ~w~n", [Probe]),
    ( sub_atom(Probe, 0, _, _, 'BAD') -> check('the blocklist and the running store agree about every reserved name', Probe, agreed) ; check('the blocklist and the running store agree about every reserved name', agreed, agreed) ),
    %% THE SUMMARY LINE IS THE PROOF THE LINT RAN, and it says what was
    %% acknowledged and what was not read.
    (   member(LS, OLines), atom_codes(Sum, LS), sub_atom(Sum, 0, _, _, 'cocolint: ')
    ->  format("~w (~w files named)~n", [Sum, NFiles]), Ran = yes
    ;   Ran = no
    ),
    check('the lint over the whole tree ran to its summary', Ran, yes),
    check('the whole tree lints clean: no finding, HARD or WARN', Got, []).

%% THE CORPUS IS THE TREE: every .pl under the directories that hold Prolog,
%% less the three the build writes -- git-ignored, and data, not programs:
%% the card's facts quote every trap they describe. lib/swipl's eight are
%% named too, and the linter leaves them unread (SWI's own sources, which
%% the blocklist is read from) and counts them in its summary.
%%
%% ELEVEN FINDINGS WERE PINNED HERE until 2.2.1, each with the argument for
%% keeping it; the tree is held to none now. Six were lessons teaching the
%% trap the rule enforces, and they acknowledge it where it stands (09's
%% C2, 38's P1; 04's F1, 07's R1 and the case test/stream.pl's W1 went with
%% their traps, in 3.33.0, 3.28.0 and 3.1.0). Three
%% were no-op imports and are gone (26, 27, library/astar.pl); the files
%% swipl also runs keep theirs, acknowledged. Lesson 10's digits//1 and
%% digit//1 joined dcg_basics' and are numeral//1 and numeral_digit//1;
%% lesson 36's main/0, twice a page, is a predicate per section;
%% library(tensor_expr) declares expr//2 the extension point lesson 39 uses
%% (`expr(_, _, _, _) :- fail.'); and test/torch-graph.pl calls the builtin
%% file_base_name/2 it used to define again. The whole tree had 122 when
%% it was first linted: the other hundred were X2 in test/stream.pl, which
%% loads library(stream) as a goal, and A1's misfires on test/tls.pl's
%% log/5.
lint_corpus(Files) :-
    findall(P, ( member(D, [bench, coworker, demo, emacs, lib, library, test, tools, tutorials]),
                 lint_walk(D, P),
                 \+ memberchk(P, ['library/flow/tables.pl', 'tools/cocolint/blocklist.pl',
                                  'tools/cocolint/traps.pl']) ),
            Ps),
    msort(Ps, Files).

lint_walk(Dir, P) :-
    exists_directory(Dir),
    directory_files(Dir, Es),
    member(E, Es),
    \+ memberchk(E, ['.', '..', '.libs', build]),
    atomic_list_concat([Dir, '/', E], Path),
    (   exists_directory(Path)
    ->  lint_walk(Path, P)
    ;   atom_concat(_, '.pl', E),
        P = Path
    ).

%% ---- the blocklist, probed against the running store ---------------------
%%
%% THE STRONGEST CHECK HERE, and it costs two processes. One file defines
%% EVERY clause-defined tier-1 name at its recorded arity and asks the
%% oracle, a second every C-dispatched one, and each must come back as the
%% load treats it: `own' where the name is not ISO -- the program's
%% definition is the program's (a C name's since 3.1.0, a library's since
%% 4.0.0) -- and refused where it is, the load saying no to an ISO name's
%% clauses as swipl's does, which the oracle reports as COLLIDED (absent). So
%% the blocklist's ISO set, cl_iso/2, is held to the store's own refusals
%% name by name. Through 3.93.3 a library's name came back COLLIDED, its
%% clauses joined; and through 3.0.4 every C name `own' with its clauses
%% dead, measured and not asserted.
%%
%% It has paid for itself three times: `sandbox/0' was a name nothing defines
%% (aggregate.pl writes `sandbox:safe_meta_predicate' and cocolog stores that
%% under the HEAD); `throw/1' sat in the clause set where the prompt would
%% have called it nondet; and gating clauses.pl itself found a 0'c literal
%% misread by BOTH clause readers at once. And a fourth (3.1.0): the second
%% file defines format/2 and msort/2, which it takes over, and the oracle's
%% own unqualified calls ran them and printed nothing -- its calls are
%% `system:' qualified now.
%%
%% GENERATED FROM blocklist.pl, THE FACTS, not from the JSON -- one line per
%% name and the same list the linter reads, so the probe cannot be testing a
%% different extraction from the one it is checking. Operator names and the
%% arity -1 control constructs are skipped: `=(_,_).' is not a clause anybody
%% writes, and a construct's arities are cl_construct_arity/2's, which N3
%% reads.
the_probe(Agent, Probe) :-
    scratch(PD),
    sh_join([Agent, '/blocklist.pl'], BL),
    gen(BL, cl_t1p, Clauses), atom_concat(PD, '/clauses.pl', CF), fixture(CF, ['myprog_marker(1).'|Clauses]),
    gen(BL, cl_t1c, CTable), atom_concat(PD, '/ctable.pl', TF), fixture(TF, ['myprog_marker(1).'|CTable]),
    sh_join(['sh ', Agent, '/oracle.sh ', CF, ' 2>/dev/null'], C1), shell(C1, CL, _),
    sh_join(['sh ', Agent, '/oracle.sh ', TF, ' 2>/dev/null'], C2), shell(C2, CT, _),
    shl(['rm -rf ', PD]),
    iso_keys(BL, Iso),
    findall(What-Own-Refused,
            ( member(What-Text, [library-CL, engine-CT]),
              atom_codes(Text, Cs), codes_lines(Cs, Ls),
              findall(K, ( member(L, Ls), oracle_line(L, own, K), K \== 'myprog_marker/1' ), Own),
              findall(K, ( member(L, Ls), oracle_line(L, 'COLLIDED', K) ), Refused) ),
            Sides),
    findall(K, ( member(_-Own-_, Sides), member(K, Own), memberchk(K, Iso) ), OwnIso),
    findall(K, ( member(_-_-Refused, Sides), member(K, Refused), \+ memberchk(K, Iso) ), RefusedNot),
    Sides = [_-Own1-Ref1, _-Own2-Ref2],
    length(Own1, NO1), length(Ref1, NR1), length(Own2, NO2), length(Ref2, NR2),
    (   ( NO1 + NR1 =:= 0 ; NO2 + NR2 =:= 0 )
    ->  Probe = 'BAD: the oracle answered nothing for a set of names'
    ;   ( OwnIso \== [] ; RefusedNot \== [] )
    ->  sh_join(['BAD: the load and cl_iso/2 disagree: the program''s own though ISO ', OwnIso, ', refused though not ', RefusedNot], Probe)
    ;   sh_join(['of the clause-defined names ', NO1, ' the program''s own and ', NR1, ' refused at load; of the C-dispatched, ', NO2, ' and ', NR2, '; the refused exactly the ISO ones'], Probe)
    ).

%% `own       foo/2' and `COLLIDED  foo/2 -- ...', oracle.sh's two answers
oracle_line(L, Tag, K) :-
    atom_codes(LA, L),
    atomic_list_concat(Parts0, ' ', LA),
    exclude(==(''), Parts0, [Tag, K|_]).

%% the blocklist's ISO set, as `Name/Arity' atoms
iso_keys(BL, Keys) :-
    read_file_to_codes(BL, Cs), codes_lines(Cs, Lines),
    findall(K, ( member(L, Lines), atom_codes(LA, L), sub_atom(LA, 0, _, _, 'cl_iso('),
                 term_to_atom(cl_iso(N, A), LA), format(atom(K), "~w/~w", [N, A]) ), Keys).

%% the .sh's awk over blocklist.pl: every `FUNCTOR('name', arity, ...)' fact
%% becomes one clause head `name(_,...,_).' -- arities below zero and names
%% that are not plain identifiers skipped, each name/arity once
gen(BL, Functor, Clauses) :-
    read_file_to_codes(BL, Cs), codes_lines(Cs, Lines),
    atom_concat(Functor, '(', Prefix),
    findall(N/A, ( member(L, Lines), atom_codes(LA, L), sub_atom(LA, 0, _, _, Prefix),
                   atomic_list_concat(Parts, '''', LA), Parts = [_, N, AText|_],
                   re_replace_atom('[^0-9-]', '', AText, ADigits), atom_number(ADigits, A), A >= 0,
                   re_match('^[a-z][a-zA-Z0-9_]*$', N),
                   %% a load asks the program's hook of every clause after
                   %% it, and one that answers anything breaks them all, the
                   %% oracle's own with them, as it does in swipl (4.0.0:
                   %% through 3.93.3 the clause set's probe answered nothing
                   %% for it, and the check said `0 of 0 confirmed')
                   N/A \== goal_expansion/2, N/A \== term_expansion/2 ), Pairs0),
    sort(Pairs0, Pairs),
    findall(C, ( member(N/A, Pairs),
                 ( A =:= 0 -> atom_concat(N, '.', C)
                 ; length(Us, A), maplist(=('_'), Us), atomic_list_concat(Us, ',', Args), sh_join([N, '(', Args, ').'], C) ) ), Clauses).

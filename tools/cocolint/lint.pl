%% cocolog -- lint.pl: cocolint, the dialect linter, as clauses.
%%
%% TIER: none. It is a tool. Run it through its wrapper:
%%
%%     sh tools/cocolint/lint.sh myprogram.pl
%%
%% or by hand, which is the same thing without the file-list plumbing:
%%
%%     cocolog --local run tools/cocolint/blocklist.pl \
%%         tools/cocolint/traps.pl tools/cocolint/clauses.pl \
%%         tools/cocolint/lint.pl "cl_lint(['myprogram.pl'])"
%%
%% WHAT IT IS FOR. cocolog is close enough to SWI that your instincts will
%% compile and far enough that they will be wrong. Every rule below exists
%% because the failure it catches is SILENT or nearly so; a loud failure needs
%% no linter, because the interpreter already names it.
%%
%%     P1  the file does not read at all
%%     N1  a head that a library the file loads defines too, the library's file
%%         no module (no module/2): the two sets of clauses are one predicate
%%     N3  a head whose NAME is a control construct: no arity escapes it
%%     N5  a head of a module/2 file, not exported, that swipl's libraries or
%%         the engine define too: the module's own in swipl, every file's here
%%     S1  a form this dialect refuses or silently reads differently
%%     T1  a use_module for a tier-1 library, which is a no-op
%%     Z1  a clause too big for a database page, or a term too big for the wire
%%     C2  one name defined in two files of one run
%%     U1  an acknowledgement that acknowledges nothing, or gives no reason
%%
%% A FINDING THE CODE MEANS IS ACKNOWLEDGED WHERE IT STANDS, by a comment
%% that names it and says why -- a lesson that shows dif/2 missing commits
%% the trap on purpose:
%%
%%     catch(dif(a, b), error(E, _), true),   % cocolint: X3 -- the lesson
%%
%% See cl_acks/3 below for the whole of the rule.
%% WHY THIS IS CLAUSES AND NOT PYTHON. A lint rule IS a clause -- a head that
%% names the rule and a body that says when it fires -- and writing them in a
%% language where a rule is a compiled regex object was the tool disagreeing
%% with the repository it lints. The rewrite also removed a whole class of
%% error: S1's patterns are TERMS now, matched by a grammar, so the six silent
%% divergences a POSIX port suffers (see cl_match below) cannot arise.
%%
%% WHAT IT REFUSES TO GUESS. It reports what it can prove from the source and
%% a blocklist extracted from this checkout. It does not run the program, does
%% not resolve a goal, and says nothing about a name it has no evidence for.
%% The collision ORACLE is the other half and lives in oracle.pl: it asks the
%% running store instead, and it catches what a blocklist cannot -- see the
%% note on N2's blind spot below.
%%
%% HONEST LIMITS. S1 is textual with comment and quote regions masked, so
%% `retract(X), fail' inside a format string is not a finding and the same
%% form spread across two lines by an unusual layout may be missed. C2 needs a
%% manifest. Nothing here type-checks, and no rule proves a program correct.

%% ---- what it depends on ----------------------------------------------
%%
%% Four files, consulted alongside this one by lint.sh, and NOT use_module'd:
%% they are generated data and a sibling tool, not libraries on the path.
%%
%%     blocklist.pl   cl_t1c/3 cl_t1p/3 cl_t2c/3 cl_t2p/3 cl_hook/3 cl_iso/2
%%                    cl_construct_arity/2
%%     traps.pl       cl_trap/7
%%     clauses.pl     cc_clauses_of/2 cc_regions/2 cc_in_region/3 cc_line_walk/6
%%
%% ======================================================================
%% ---- what used to be here: the accepted directives -------------------
%% ======================================================================

%% THE FOURTEEN ARE GONE, and so is rule D1 with them. A directive is a
%% GOAL now (lib/kb-pred.cicili: coco_directive falls through to the seam
%% coco_goal_install fills in), run in file order, and one that fails or
%% throws is reported and the load CARRIES ON. There is nothing silent left
%% for a rule to catch: an unknown directive says so on stderr at load time,
%% which is exactly the loud failure this linter exists not to duplicate.
%%
%% WHAT SURVIVED IS D2, and it survived because the report is not the whole
%% of it: `:- table p/1.' parses (table is a prefix operator, as swipl's,
%% since 3.2.0, as are thread_local, volatile, module_transparent and
%% public, which are declarations here), table/1 is an unknown procedure,
%% and the load says so and goes on -- with p/1 untabled, so a left-recursive
%% definition that tabling would have ended loops at run time, far from the
%% report. It is an S1 pattern row in traps.jsonl and needs no code here.

%% TIER 1 IS ALWAYS PRESENT. The first row is compiled in, the second is read
%% from lib/swipl at start-up. A use_module for any of them is a directive
%% that does nothing, and none is written anywhere in this repository.
cl_tier1(apply).      cl_tier1(builtins).  cl_tier1(dcg).
cl_tier1(files).      cl_tier1(library).   cl_tier1(lists).
cl_tier1(zigurat).
cl_tier1(assoc).      cl_tier1(pairs).     cl_tier1(ordsets).
cl_tier1(yall).       cl_tier1(aggregate). cl_tier1(ugraphs).
cl_tier1(dcg_basics). cl_tier1(dcg_high_order).

%% ---- severity --------------------------------------------------------
%%
%% HARD MEANS IT FAILS SILENTLY, which is the only test applied. A finding
%% that the interpreter would itself have shouted about does not need to stop
%% a build.
cl_severity(p1, hard).  cl_severity(n1, hard).
cl_severity(n3, hard).  cl_severity(s1, hard).  cl_severity(n5, warn).
cl_severity(c2, hard).
cl_severity(t1, warn).  cl_severity(z1, warn).  cl_severity(u1, warn).

%% A1 IS GONE, with the trap it named (2.0.0): an integer kept 61 bits and
%% arithmetic past them wrapped in silence, so a literal at or above 2^59
%% was a warning. Integers are 64 bits now and a result past them raises
%% evaluation_error(int_overflow) -- loud, the interpreter's own word, which
%% is not this linter's business (HARD means it fails SILENTLY).

%% A row must fit inside a database page, and the store's own budget --
%% `clause_max', settled in coco_zg_attach -- is
%%
%%     page - 190 - length(knowledge base name) - length(predicate name)
%%
%% measured at three page sizes and three name lengths. On an 8192 page
%% (the default before 1.10.0, and every store made before it keeps it; a
%% new store is on 65536) with a knowledge base called `main' that is 7998
%% minus the head's name, so 7800 sits DELIBERATELY BELOW it: a linter has
%% no store to ask, cannot know the page or which knowledge base a program
%% will be run against, and a warning that fires a couple of hundred bytes
%% early costs a sentence while one that fires late costs a transaction.
%% Erring the other way is the direction that must not happen.
cl_page_bytes(7800).
%% The client refuses earlier and differently: a Text is a 16-bit length.
cl_wire_bytes(65535).

%% ======================================================================
%% ---- the rules --------------------------------------------------------
%% ======================================================================

%% cl_file(+File, +Imports, -Findings) is det.
%% Every finding in one file, sorted by line then column, less the ones the
%% file acknowledges; cl_file/4 also counts those.
%%
%% ONE READ AND ONE SCAN, then every rule over the result. Reading the file
%% per rule would be nine walks of it, and cc_regions/2 alone is the expensive
%% one.
%%
%% EVERY PHASE IS COPIED OUT THROUGH cl_kept/2, BECAUSE A DETERMINISTIC PROOF
%% NEVER GIVES ITS HEAP BACK. Each phase is a walk with no choice point in it,
%% cocolog reclaims the heap only on backtracking, and so every phase left
%% every frame it made behind it: a 1.1 MB library file
%% (3 042 clauses) took one process to 9.7 GB, a third of test/lint.pl's corpus
%% lint was the kernel handing that heap fresh pages, and a second lint beside
%% it was killed for want of memory. Copied out, the same file holds the heap
%% at 58 MB and the same inferences take a third of the time.
cl_file(File, Imports0, Findings) :-
    cl_file(File, Imports0, Findings, _).

cl_file(File, Imports0, Findings, NAck) :-
    cl_file(File, Imports0, Findings, NAck, _, _).

%% and the libraries the file itself imports, and the files it includes
cl_file(File, Imports0, Findings, NAck, Imports1, Incs) :-
    read_file_to_codes(File, Codes),
    cl_kept(Clauses, cc_clauses_of(File, Clauses)),
    cl_kept(Regions, cc_regions(Codes, Regions)),
    cl_kept(Texts, cl_texts(Clauses, Codes, Texts)),
    cl_zip(Clauses, Texts, Pairs),
    cl_kept(Imports1, cl_imports(Pairs, Codes, Regions, Imports1)),
    cl_kept(Incs, cl_includes(File, Pairs, Incs)),
    append(Imports0, Imports1, Imports),
    cl_kept(F2, cl_rule_t1(File, Pairs, F2)),
    cl_module_of(Pairs, Mod),
    cl_kept(F3, cl_rule_n(File, Clauses, Imports, Mod, F3)),
    cl_kept(F4, cl_rule_s1(File, Codes, Regions, Imports, F4)),
    cl_kept(F6, cl_rule_z1(File, Regions, Pairs, F6)),
    append([F2, F3, F4, F6], All),
    cl_kept(Acks, cl_acks(Codes, Regions, Acks)),
    cl_acknowledge(File, Codes, Acks, All, Kept, NAck),
    cl_sort_findings(Kept, Findings).

%% ---- includes: one file of a program, read in another ---------------------
%%
%% AN INCLUDED FILE IS PART OF THE FILE THAT INCLUDES IT (3.13.1), as the
%% engine reads it where its `:- include' stands (lib/kb-consult.cicili) and
%% as swipl's include/1 is textual. So a file a run lints is linted with the
%% files it includes, at any depth, as one unit: each file's findings at its
%% own lines, each with the imports of the whole unit -- a library the
%% includer loads counts for an included file, and one an include loads for
%% the includer -- a file another
%% file of the run includes is linted once, as part of that one, and one
%% name in two files of a unit is no C2. Through 3.13.0 the linter read each
%% file alone. Where an include finds its file is the engine's (beside the
%% includer, then the working directory, a Prolog source by
%% absolute_file_name/3); one it cannot find, or a file already in the
%% unit, adds nothing.
cl_includes(File, Pairs, Incs) :-
    findall(P, ( member(cc_clause(_, _, directive(include, 1))-Text, Pairs),
                 atom_codes(A, Text),
                 catch(term_to_atom(T, A), _, fail),
                 nonvar(T), T = (:- D), nonvar(D), D = include(Spec),
                 cl_include_file(Spec, File, P) ), Incs).

cl_include_file(Spec, From, Path) :-
    nonvar(Spec),
    file_directory_name(From, D0),
    absolute_file_name(D0, D),
    absolute_file_name(Spec, Path, [file_type(prolog), access(read), relative_to(D),
                                    file_errors(fail)]), !.

%% the run's files as units u(Top, Members), each member m(File, Findings,
%% NAck): a file another file of the run includes is no unit of its own,
%% unless nothing of the run reached it (two that include each other)
cl_units(Rs, Units) :-
    findall(A, ( member(_-r(_, _, _, Incs), Rs), cl_reach(Incs, [], R), member(A, R) ), Inc0),
    sort(Inc0, Inc),
    cl_units_(Rs, Inc, [], Done, Units0),
    findall(F-R, ( member(F-R, Rs), absolute_file_name(F, FA), \+ memberchk(FA, Done) ), Left),
    cl_units_(Left, [], Done, _, Units1),
    append(Units0, Units1, Units).

cl_units_([], _, Done, Done, []).
cl_units_([File-R|Rs], Inc, Done0, Done, Units) :-
    absolute_file_name(File, FA),
    (   ( memberchk(FA, Inc) ; memberchk(FA, Done0) )
    ->  cl_units_(Rs, Inc, Done0, Done, Units)
    ;   cl_unit(File, FA, R, Done0, U, Done1),
        Units = [U|Units1],
        cl_units_(Rs, Inc, Done1, Done, Units1)
    ).

%% every file the queue includes, at any depth
cl_reach([], Seen, Seen).
cl_reach([F|Fs], Seen, All) :-
    (   memberchk(F, Seen)
    ->  cl_reach(Fs, Seen, All)
    ;   cl_file_includes(F, Incs),
        append(Fs, Incs, Q),
        cl_reach(Q, [F|Seen], All)
    ).

cl_file_includes(File, Incs) :-
    catch(read_file_to_codes(File, Codes), _, fail), !,
    cl_kept(Clauses, cc_clauses_of(File, Clauses)),
    cl_kept(Texts, cl_texts(Clauses, Codes, Texts)),
    cl_zip(Clauses, Texts, Pairs),
    cl_includes(File, Pairs, Incs).
cl_file_includes(_, []).

%% a unit: its top, then each file it includes not linted before, each
%% linted again with the unit's imports where they add to its own
cl_unit(File, FA, r(Fs, K, Imps, Incs), Done0, u(File, [M0|MIs]), Done) :-
    cl_unit_walk(Incs, [FA|Done0], Done, Ins),
    findall(I, ( member(m0(_, _, _, IIs), Ins), member(I, IIs) ), IAll),
    append(Imps, IAll, U0),
    sort(U0, UImps),
    cl_unit_member(File, Fs, K, Imps, UImps, M0),
    findall(M, ( member(m0(IF, IFs, IK, IIs), Ins), cl_unit_member(IF, IFs, IK, IIs, UImps, M) ), MIs).

cl_unit_walk([], Done, Done, []).
cl_unit_walk([P|Ps], Done0, Done, Ins) :-
    (   ( memberchk(P, Done0) ; cl_vendored(P) )
    ->  cl_unit_walk(Ps, Done0, Done, Ins)
    ;   cl_file(P, [], PFs, PK, PImps, PIncs),
        Ins = [m0(P, PFs, PK, PImps)|Ins1],
        append(Ps, PIncs, Ps1),
        cl_unit_walk(Ps1, [P|Done0], Done, Ins1)
    ).

cl_unit_member(F, Fs, K, Own, UImps, m(F, Fs1, K1)) :-
    (   subtract(UImps, Own, [])
    ->  Fs1 = Fs, K1 = K
    ;   cl_file(F, UImps, Fs1, K1)
    ).

%% cl_kept(?X, :Goal) is semidet.
%% Goal proved once, X bound to a COPY of what it bound there, and the heap
%% the proof used given back: a findall/3 winds the heap back to where it
%% began once its goal has no more answers, and keeps only the copy.
cl_kept(X, Goal) :- findall(X, once(Goal), [X]).

%% ---- T1: a use_module for a tier-1 library ---------------------------

cl_rule_t1(File, Pairs, Findings) :-
    findall(F,
            ( member(cc_clause(Span, _, directive(use_module, _))-Text, Pairs),
              cl_library_arg(Text, Lib),
              cl_tier1(Lib),
              format(atom(Msg),
                     "`library(~w)' is TIER 1 -- compiled in or preloaded. This directive succeeds and does nothing.", [Lib]),
              cl_finding(File, Span, t1, none, Msg,
                         'delete it', 'CLAUDE.md, the two tier-1 rows', F) ),
            Findings).

%% ---- N1, N3, N5: the collisions ----------------------------------------
%%
%% WHAT A PROGRAM'S DEFINITION OF A NAME THAT IS TAKEN MEETS, since 4.0.0, is
%% swipl's rule, and it needs no linter: member/2, digit//1, format/2,
%% library(async)'s go/1 or library(tcp)'s tcp_connect/2 defined by the
%% program is the program's alone, the library's own calls keeping the
%% library's; one the file imports by name, and an ISO one, is refused at
%% load, loudly; one it imports with its whole library is the program's with
%% a warning. Through 3.93.3 the clauses of a library's name merged (the old
%% N1) and a loaded module's name was dead code (N2, gone).
%%
%% WHAT IS LEFT IS SILENT. A library file with no module/2 -- most of
%% library/*.pl -- defines its predicates in the program's one namespace, as
%% swipl loads such a file into user, so a program's clauses for one join it
%% (N1); a construct's clauses are never called (N3); and a definition a
%% module/2 file keeps to itself in swipl is every file's of the program here
%% (N5). N3 before the others: a head is reported once.
cl_rule_n(File, Clauses, Imports, Mod, Findings) :-
    findall(N/A-Span,
            ( member(cc_clause(Span, head(N, A), Kind), Clauses),
              Kind \= directive(_, _) ),
            Pairs0),
    cl_first_each(Pairs0, Pairs),
    findall(F,
            ( member(N/A-Span, Pairs),
              cl_dcg_note(Clauses, N, A, Note),
              cl_collision(N, A, Imports, Mod, Note, Rule, Msg, Fix, Cite),
              cl_finding(File, Span, Rule, none, Msg, Fix, Cite, F) ),
            Findings).

%% The file's module/2 as m(Name, Exports), or `none'
cl_module_of(Pairs, m(M, Ex)) :-
    member(cc_clause(_, _, directive(module, 2))-Text, Pairs),
    atom_codes(A, Text),
    catch(term_to_atom(T, A), _, fail),
    nonvar(T), T = (:- D), nonvar(D), D = module(M, Ex0),
    atom(M), M \== user, is_list(Ex0), !,
    findall(PI, cl_multifile(Pairs, PI), Ms), append(Ex0, Ms, Ex).
cl_module_of(_, none).

%% WHAT THE FILE DECLARES multifile IS NO MODULE'S OWN (4.10.0): a hook that it
%% gives clauses to, `:- multifile prolog:message//1.', is everybody's in swipl too
cl_multifile(Pairs, PI) :-
    member(cc_clause(_, _, directive(multifile, 1))-Text, Pairs),
    atom_codes(A, Text),
    catch(term_to_atom(T, A), _, fail),
    nonvar(T), T = (:- D), nonvar(D), D = multifile(Spec),
    cl_spec_of(Spec, PI).

cl_spec_of(S, _) :- var(S), !, fail.
cl_spec_of(_:S, PI) :- !, cl_spec_of(S, PI).
cl_spec_of((A, B), PI) :- !, ( cl_spec_of(A, PI) ; cl_spec_of(B, PI) ).
cl_spec_of(L, PI) :- is_list(L), !, member(S, L), cl_spec_of(S, PI).
cl_spec_of(PI, PI).

cl_exported(N, A, Ex) :- member(E, Ex), nonvar(E), E = N/A, !.
cl_exported(N, A, Ex) :- member(E, Ex), nonvar(E), E = N//B, integer(B), A =:= B + 2, !.

%% A DECLARED EXTENSION POINT IS A COLLISION THAT IS MEANT. library/httpd.pl's
%% `httpd_page(_,_,_) :- fail.' exists so a program can add its own pages;
%% blocking it would tell every httpd user to rename the one predicate they
%% are supposed to write. The list comes from blocklist.pl, so the linter and
%% the oracle excuse exactly the same names.
cl_collision(N, A, _, _, _, _, _, _, _) :- cl_hook(N, A, _), !, fail.

%% N3 -- a control construct, at an arity the step runs it at
%% (cl_construct_arity/2, tools/flow/tables.pl's; at every arity for the
%% engine's own `$' markers, which that table leaves out): taken by interned
%% id before the builtin table and before the store, so the clauses load and
%% NOTHING CALLS THEM, and no runtime check sees them. Not an ISO one (since
%% 3.1.0 the load refuses its clauses and says so, as swipl's does: loud),
%% nor not/1, ignore/1, trace/0 and notrace/0, which a program file takes
%% over as swipl lets one (lib/kb.cicili's coco_claim_kind), nor one at
%% another arity, which is a predicate like any other (`once/2'). In
%% blocklist.pl a construct is arity -1.
cl_collision(N, A, _, _, _, n3, Msg, 'rename it',
             'lib/solve.cicili:229-242, run in lib/solve-loop.cicili') :-
    cl_t1c(N, -1, _),
    cl_construct_runs(N, A),
    \+ cl_iso(N, A),
    \+ cl_taken_construct(N, A),
    !,
    format(atom(Msg),
           "`~w/~w' is a CONTROL CONSTRUCT the engine runs in place, before the builtin table and the store: your clauses load, listing/1 shows them, and nothing calls them.", [N, A]).

%% N1 -- defined by a library file the program loads that is no module: the
%% two sets of clauses are one predicate, and the library's own calls run the
%% program's too.
cl_collision(N, A, Imports, _, Note, n1, Msg, Fix, Cite) :-
    cl_joined(N, A, Imports, M),
    format(atom(Msg),
           "`~w/~w' is library(~w)'s~w, whose file has no module/2: your clauses JOIN the library's in one predicate, after them where the file is loaded first, and the library's own calls run yours.", [N, A, M, Note]),
    format(atom(Fix),
           "prefix it -- and `listing(~w/~w)' shows both sets of clauses in the order they will be tried",
           [N, A]),
    Cite = 'lib/kb-consult.cicili, coco_pred_shared'.

%% N5 -- a name of swipl's libraries' or of the engine's that a file with
%% module/2 defines and does not export: private to the module in swipl, and
%% here the one definition every file of the program calls (the libraries
%% keep theirs). Silent, and nothing at all where the file is the whole
%% program or its definition is the usual one.
cl_collision(N, A, _, m(M, Ex), Note, n5, Msg, Fix, Cite) :-
    cl_reserved(N, A, Where),
    \+ cl_exported(N, A, Ex),
    format(atom(Msg),
           "`~w/~w' is ~w's~w, and module ~w defines it for itself: cocolog has one namespace, so every other file of the program that calls it calls this one, where swipl keeps it to ~w.", [N, A, Where, Note, M, M]),
    Fix = 'prefix it, or export it if the program is to call it',
    Cite = 'COMPAT.md, the row on modules'.

cl_reserved(N, A, Where) :- cl_t1p(N, A, Where), !.
cl_reserved(N, A, Where) :- cl_t1c(N, A, Where), A >= 0, \+ cl_iso(N, A), !.

%% The library file with no module/2 that defines N/A, of those imported
cl_joined(N, A, Imports, M) :- member(M, Imports), cl_t2p(M, N, A), \+ cl_module(M), !.

%% The arities the step runs construct N at; every arity where the table
%% names none of N's (the engine's own markers).
cl_construct_runs(N, A) :- cl_construct_arity(N, _), !, cl_construct_arity(N, A).
cl_construct_runs(_, _).

%% What a program file's clause takes over though it is a construct's name.
cl_taken_construct(not, 1).
cl_taken_construct(ignore, 1).
cl_taken_construct(trace, 0).
cl_taken_construct(notrace, 0).

%% A DCG HEAD OCCUPIES ARITY+2, and the message has to say so or the reader
%% goes looking for a `digits/3' they never wrote.
cl_dcg_note(Clauses, N, A, ' (a DCG head occupies arity+2)') :-
    member(cc_clause(_, head(N, A), dcg), Clauses),
    !.
cl_dcg_note(_, _, _, '').

%% ---- S1: the banned forms --------------------------------------------
%%
%% THE PATTERNS ARE TERMS, MATCHED BY A GRAMMAR. library(text) binds glibc's
%% regcomp(REG_EXTENDED), and porting the seventeen to it loses six things,
%% three of them SILENTLY: \d becomes a literal `d'; lazy .*? compiles and is
%% greedy; lookaround and (?:...) fail with no error; [^\n] reads as "not
%% backslash, not n"; a rejected pattern is indistinguishable from a miss;
%% and there are no flags. Worst for this job: nothing in that binding answers
%% WHERE a match was, and every finding here is a file:line:col.
%%
%% MASKED BY REGION, and the mask is per trap. `code' means a match inside a
%% quote or a comment is not a finding -- without it a tutorial explaining
%% `retract(X), fail' is reported as committing it. `text' means a quote
%% counts as code, which L1 needs because the form it looks for lives
%% inside a quote by construction (as F1's format directives did, until
%% 3.33.0). NOTHING scans comments: a comment naming '[|]' documents the
%% rule rather than breaking it.
%%
%% AND A MATCH THAT OPENS ON AN ESCAPED BACKSLASH IS NO MATCH (cl_escaped_backslash/2).
%% Inside a quote `\\u0041' is a backslash and the letters u0041 -- what every
%% JSON test writes, and what the reader takes without a word -- yet card row
%% E1's `\u' and four hex digits (retired at 3.1.0, when the reader took the
%% escape) matched at its SECOND backslash, six HARD findings in
%% test/serialize.pl over code that was right. A text scan sees the bytes, the
%% reader sees pairs, so the scan is asked what the reader would have made of
%% the backslash it opens on.
cl_rule_s1(File, Codes, Regions, Imports, Findings) :-
    findall(tr(Id, Scan, P, Set, Pre, Why, Fix, Cite),
            ( cl_trap(Id, _, Scan, P, Why, Fix, Cite),
              cl_first(P, Set), cl_prefix(P, Pre) ),
            Traps),
    findall(S, member(tr(_, _, _, S, _, _, _, _), Traps), Sets),
    cl_union(Sets, Union),
    cl_s1_index(Union, Traps, Index),
    cl_s1_hits(Codes, -1, 0, Index, Union, Raw),
    cl_s1_nonoverlap(Raw, Kept),
    findall(F,
            ( member(hit(Id, Off, _), Kept),
              member(tr(Id, Scan, _, _, _, Why, Fix, Cite), Traps),
              \+ cl_trap_lifted(Id, Imports),
              cl_skip_kinds(Scan, Kinds),
              \+ cc_in_region(Regions, Off, Kinds),
              \+ ( Scan == text, cl_escaped_backslash(Codes, Off) ),
              format(atom(Msg), "[~w] ~w", [Id, Why]),
              cl_finding_off(File, Codes, Off, s1, Id, Msg, Fix, Cite, F) ),
            Findings).

%% cl_escaped_backslash(+Codes, +Off) is semidet.
%% The code at Off is a backslash that an ODD run of backslashes right before it
%% has already used: the second of a pair, as the reader pairs them from the
%% left. `\\u0041' is escaped at its second backslash; `\\\u0041' is not, for
%% the first two are a pair and the third opens a real escape. A code that is
%% not a backslash is never escaped, so a hit on `~t' or `'[|]'' passes through.
cl_escaped_backslash(Codes, Off) :-
    cl_backslash_run(Codes, Off, 0, Run, Rest),
    Rest = [92|_],
    Run mod 2 =:= 1.

cl_backslash_run(Rest, 0, Run, Run, Rest) :- !.
cl_backslash_run([92|T], N, R0, Run, Rest) :- !,
    N1 is N - 1, R1 is R0 + 1, cl_backslash_run(T, N1, R1, Run, Rest).
cl_backslash_run([_|T], N, _, Run, Rest) :-
    N1 is N - 1, cl_backslash_run(T, N1, 0, Run, Rest).

%% ONE WALK FOR ALL SEVENTEEN, GATED TWICE. Seventeen separate searches each
%% walked the whole file -- measured four seconds on a 26 KB file, the linter's
%% dominant cost. Here the file is walked once, and at each position the union
%% of every pattern's first-code set decides in ONE memberchk whether any
%% pattern could start there at all. Only then are the individual patterns
%% tried, and only those whose own set admits the code.
%%
%% The union is not tiny -- the names the patterns look for start at half
%% the lowercase letters -- but it excludes
%% whitespace, capitals and most punctuation, which is most of a source file.
%% INDEXED BY FIRST CODE. Trying all seventeen at every position the union
%% admits was three seconds on library/html.pl; a code that only one pattern
%% can start with should try one pattern. The index is a sorted list of
%% Code-Traps built once per run.
cl_s1_index(any, Traps, any(Traps)) :- !.
cl_s1_index(Union, Traps, Index) :-
    findall(C-Mine,
            ( member(C, Union),
              findall(T, ( member(T, Traps),
                           T = tr(_, _, _, Set, _, _, _, _),
                           cl_first_ok(Set, C) ), Mine) ),
            Index).

cl_s1_at_code(any(Ts), _, Ts) :- !.
cl_s1_at_code(Index, C, Ts) :- memberchk(C-Ts, Index).

cl_s1_hits([], _, _, _, _, []).
cl_s1_hits([C|T], Prev, Pos, Index, Union, Hits) :-
    Pos1 is Pos + 1,
    (   cl_first_ok(Union, C),
        cl_s1_at_code(Index, C, Mine)
    ->  cl_s1_try(Mine, C, Prev, [C|T], Pos, Here),
        append(Here, More, Hits),
        cl_s1_hits(T, C, Pos1, Index, Union, More)
    ;   cl_s1_hits(T, C, Pos1, Index, Union, Hits)
    ).

cl_s1_try([], _, _, _, _, []).
cl_s1_try([tr(Id, _, P, Set, Pre, _, _, _)|Ts], C, Prev, Codes, Pos, Hits) :-
    (   cl_first_ok(Set, C),
        cl_prefix_ok(Pre, Codes),
        cl_at(P, Prev, Codes, Rest)
    ->  cl_len(Codes, Rest, Len),
        Hits = [hit(Id, Pos, Len)|More]
    ;   Hits = More
    ),
    cl_s1_try(Ts, C, Prev, Codes, Pos, More).

%% NON-OVERLAPPING PER PATTERN, which is what Python's finditer does and
%% therefore what the golden output was produced with: after a match the next
%% search for THAT pattern resumes at its end. A zero-length match advances by
%% one, or the filter would keep every position.
cl_s1_nonoverlap(Raw, Kept) :-
    findall(Id, member(hit(Id, _, _), Raw), Ids0),
    sort(Ids0, Ids),
    findall(H,
            ( member(Id, Ids),
              findall(hit(Id, O, L), member(hit(Id, O, L), Raw), Mine),
              cl_nonoverlap_run(Mine, -1, Run),
              member(H, Run) ),
            Kept).

cl_nonoverlap_run([], _, []).
cl_nonoverlap_run([hit(Id, O, L)|T], End, Out) :-
    (   O >= End
    ->  Next is O + max(L, 1),
        Out = [hit(Id, O, L)|Rest],
        cl_nonoverlap_run(T, Next, Rest)
    ;   cl_nonoverlap_run(T, End, Out)
    ).

cl_skip_kinds(code, [quote, comment]).
cl_skip_kinds(text, [comment]).

%% ---- Z1: a clause too big for a page ---------------------------------
%%
%% MEASURED WITH THE COMMENTS TAKEN OUT, because raw source is not the proxy
%% it looks like: a clause is stored as canonical TEXT and a comment is not
%% part of the term at all. Runs of whitespace outside quotes collapse for the
%% same reason. What is left is not the canonical form -- quoting can lengthen
%% an atom, operators are rewritten -- but it is within a few per cent, which
%% is what a budget check needs.
cl_rule_z1(File, Regions, Pairs, Findings) :-
    cl_z1_walk(Pairs, Regions, File, Findings).

%% IN STEP WITH THE REGIONS ACROSS THE CLAUSES TOO, not only inside one. The
%% spans arrive in source order (cl_texts_/4 walks them forward) and so do
%% the regions, so a region that ends before one clause begins ends before
%% every later one: it is dropped here, once, and each clause shifts only the
%% regions that begin inside it. The first version shifted the WHOLE region
%% list for every clause, which is clauses times regions -- measured 233
%% million inferences and fifty seconds on the 3 042 clauses
%% of a 1.1 MB library file, the largest single cost of test/lint.pl's corpus lint.
cl_z1_walk([], _, _, []).
cl_z1_walk([cc_clause(Span, _, _)-Text|Ps], Regions0, File, Findings) :-
    Span = at(Off, _, _, _),
    cl_drop_past(Regions0, Off, Regions),
    cl_stored_size(Text, Span, Regions, N),
    (   cl_z1_message(N, Msg, Fix, Cite)
    ->  cl_finding(File, Span, z1, 'Z1', Msg, Fix, Cite, F),
        Findings = [F|More]
    ;   Findings = More
    ),
    cl_z1_walk(Ps, Regions, File, More).

cl_z1_message(N, Msg, 'split it', 'client/zigurat.c:905-915') :-
    cl_wire_bytes(W), N > W, !,
    format(atom(Msg),
           "[Z1] this clause is ~~~w bytes stored. A Text is limited to 65535 bytes on the wire and the CLIENT refuses it -- earlier and differently from the page limit. (Only under --kb or --embed; a --local run stores nothing.)", [N]).
cl_z1_message(N, Msg,
              'chunk it, and assert the completion mark in the same turn',
              'parsi/01-schema.parsi:20-35') :-
    cl_page_bytes(P), N > P,
    format(atom(Msg),
           "[Z1] this clause is ~~~w bytes stored, over the ~w-byte page budget. A row must fit in a page and the refusal arrives at the TURN'S FLUSH -- and under --embed not even then: measured, the writing process exits 0 with empty stderr and the clause is simply absent for the next reader. (Only under --kb or --embed; a --local run stores nothing.)", [N, P]).

%% ONE LOCKSTEP PASS, because the characters are visited in ascending order
%% and so are the regions. The first version asked cc_in_region/3 per byte,
%% which scans the region list from the front every time: 32 KB against 500
%% regions is sixteen million comparisons, and it measured FORTY-THREE SECONDS
%% on tutorials/library/36-llm.pl -- ninety per cent of the whole linter. Here
%% the region list is consumed as the walk advances and never re-examined.
cl_stored_size(Text, at(Off, _, _, Len), Regions, N) :-
    End is Off + Len,
    cl_shift_regions(Regions, Off, End, Local),
    cl_size_walk(Text, 0, Local, no, Out),
    cl_trim(Out, Trimmed),
    length(Trimmed, N).

%% A region that begins at or past the clause's end cannot touch its text,
%% and the regions are in order, so the shift stops at the first of them.
cl_shift_regions([], _, _, []).
cl_shift_regions([reg(A, B, K)|Rs], Off, End, Out) :-
    (   A >= End
    ->  Out = []
    ;   B1 is B - Off,
        (   B1 =< 0
        ->  cl_shift_regions(Rs, Off, End, Out)
        ;   A1 is A - Off,
            Out = [reg(A1, B1, K)|Rest],
            cl_shift_regions(Rs, Off, End, Rest)
        )
    ).

%% A COMMENT IS NOT PART OF THE TERM AT ALL, so it goes; whitespace outside a
%% quote collapses to one space; everything else is kept as it stands. What is
%% left is not the canonical form -- quoting can lengthen an atom, operators
%% are rewritten -- but it is within a few per cent, which is what a budget
%% check needs.
cl_size_walk([], _, _, _, []).
cl_size_walk([C|T], Pos, Regions0, Run, Out) :-
    cl_drop_past(Regions0, Pos, Regions),
    Pos1 is Pos + 1,
    (   Regions = [reg(A, _, comment)|_], A =< Pos
    ->  cl_size_walk(T, Pos1, Regions, Run, Out)
    ;   Regions = [reg(A, _, quote)|_], A =< Pos
    ->  Out = [C|Out1], cl_size_walk(T, Pos1, Regions, no, Out1)
    ;   cl_layout(C)
    ->  (   Run == yes
        ->  cl_size_walk(T, Pos1, Regions, yes, Out)
        ;   Out = [32|Out1], cl_size_walk(T, Pos1, Regions, yes, Out1)
        )
    ;   Out = [C|Out1], cl_size_walk(T, Pos1, Regions, no, Out1)
    ).

%% Regions that end at or before POS can never match again -- the walk only
%% goes forward -- so drop them once rather than skipping them every byte.
cl_drop_past([reg(_, B, _)|Rs], Pos, Out) :- B =< Pos, !, cl_drop_past(Rs, Pos, Out).
cl_drop_past(Rs, _, Rs).

cl_trim(Cs, Out) :-
    cl_ws_run(Cs, C1),
    reverse(C1, R1),
    cl_ws_run(R1, R2),
    reverse(R2, Out).

%% ---- C2: one name, two files -----------------------------------------
%%
%% ONLY UNDER A MANIFEST. C2 asks whether two files of ONE PROGRAM define the
%% same name, and a bag of unrelated files is not a program: run over all 47
%% tutorials it reports main/0 forty-five times, which is true and useless.
%% A UNIT IS ONE FILE (3.13.1): its includes' heads are its own
cl_rule_c2(Units, Findings) :-
    findall(K-Top,
            ( member(u(Top, Ms), Units), member(m(File, _, _), Ms),
              cc_heads_of(File, Ks), member(K, Ks) ),
            Pairs),
    keysort(Pairs, Sorted),
    findall(F,
            ( cl_grouped(Sorted, K, Wheres),
              Wheres = [_, _|_],
              cl_join(Wheres, ' and ', Joined),
              format(atom(Msg),
                     "`~w' is defined in ~w. One run consults them all into one store and consult appends.", [K, Joined]),
              Units = [u(First, _)|_],
              F = cl_finding(First, 1, 1, c2, hard, none, Msg,
                             'keep it in one file', none) ),
            Findings).

cl_grouped(Pairs, K, Wheres) :-
    findall(K0, member(K0-_, Pairs), Ks0),
    sort(Ks0, Ks),
    member(K, Ks),
    findall(W, member(K-W, Pairs), Wheres0),
    sort(Wheres0, Wheres).

%% ---- acknowledgements, and U1 ------------------------------------------
%%
%% A FINDING IS ACKNOWLEDGED BY A COMMENT THAT NAMES IT AND SAYS WHY:
%%
%%     % cocolint: ID ... -- the reason
%%
%% the marker first in a line comment (after its run of `%' and blanks),
%% then each ID the finding renders -- the trap for S1, `X2', `R1'; the rule
%% for the others, `T1', `N1', `Z1' -- then `--' and the reason, which is
%% REQUIRED: an acknowledgement is a claim that the form is meant, and the
%% reason is the argument for it. On a line of code the comment covers that
%% line; alone on its line it covers the next one. Several IDs go in one
%% comment.
%%
%% WHY A TREE THAT LINTS CLEAN NEEDS THEM AT ALL. Some findings are the
%% point of the code that trips them: a lesson that shows the failure-driven
%% loop removing ONE clause, a case pinning what write_canonical/2 writes,
%% the linter's own fixture walking into every trap. Rewriting such code to
%% slip past a pattern hides the trap from the reader the rule was written
%% for; a pinned list of known findings, kept in a test, hides it from the
%% file. The comment keeps it where somebody reading the code sees it.
%%
%% U1 KEEPS THEM HONEST. An acknowledgement whose finding has gone -- the
%% code was mended, the line moved, the trap retired -- would go on to
%% excuse whatever lands there next, so it is a finding itself, and so is
%% one with no reason. COCO_LINT_NO_ACK=1 reads none of them, which is how
%% test/lint.pl sees every rule still fire on selftest/traps.pl.

%% cl_acks(+Codes, +Regions, -Acks) is det.
%% Every acknowledgement in a file, as ack(Off, Line, Covers, Ids, Why): the
%% offset of its `%', its line, the line it covers, its IDs, and its reason
%% as codes (`none' when it gives none). ONE WALK, from region to region,
%% counting the lines and whether a line has held anything but blanks so far
%% -- which is what tells a comment alone on its line from one after code.
cl_acks(Codes, Regions, Acks) :-
    (   getenv('COCO_LINT_NO_ACK', V), V \== ''
    ->  Acks = []
    ;   cl_ack_walk(Regions, Codes, 0, 1, true, Acks)
    ).

cl_ack_walk([], _, _, _, _, []).
cl_ack_walk([reg(A, _, K)|Rs], Codes, Pos, Line0, Blank0, Acks) :-
    N is A - Pos,
    cl_ack_skip(N, Codes, Line0, Blank0, Here, Line, Blank),
    (   K == comment,
        cl_ack_text(Here, Ids, Why)
    ->  ( Blank == true -> Covers is Line + 1 ; Covers = Line ),
        Acks = [ack(A, Line, Covers, Ids, Why)|More]
    ;   Acks = More
    ),
    cl_ack_walk(Rs, Here, A, Line, Blank, More).

cl_ack_skip(0, L, Ln, B, L, Ln, B) :- !.
cl_ack_skip(_, [], Ln, B, [], Ln, B) :- !.
cl_ack_skip(N, [C|T], Ln0, B0, R, Ln, B) :-
    N1 is N - 1,
    (   C =:= 10 -> Ln1 is Ln0 + 1, B1 = true
    ;   cl_ack_space(C) -> Ln1 = Ln0, B1 = B0
    ;   Ln1 = Ln0, B1 = false
    ),
    cl_ack_skip(N1, T, Ln1, B1, R, Ln, B).

cl_ack_space(32).  cl_ack_space(9).  cl_ack_space(13).

%% The comment's own text: `%'s, blanks, the marker, the IDs, the reason.
cl_ack_text([0'%|T0], Ids, Why) :-
    cl_ack_drop(T0, 0'%, T1),
    cl_ack_blanks(T1, T2),
    append("cocolint:", T3, T2),
    cl_ack_ids(T3, Ids, T4),
    Ids \== [],
    cl_ack_blanks(T4, T5),
    (   append("--", T6, T5),
        cl_ack_blanks(T6, T7),
        cl_ack_line(T7, Why0),
        Why0 \== []
    ->  Why = Why0
    ;   Why = none
    ).

cl_ack_drop([C|T], C, R) :- !, cl_ack_drop(T, C, R).
cl_ack_drop(L, _, L).

cl_ack_blanks([C|T], R) :- cl_ack_space(C), !, cl_ack_blanks(T, R).
cl_ack_blanks(L, L).

%% IDs are a capital and then capitals and digits, apart by blanks or commas.
cl_ack_ids(L0, Ids, Rest) :-
    cl_ack_seps(L0, L1),
    (   L1 = [C|T], C >= 0'A, C =< 0'Z
    ->  cl_ack_idtail(T, Cs, L2),
        atom_codes(Id, [C|Cs]),
        Ids = [Id|More],
        cl_ack_ids(L2, More, Rest)
    ;   Ids = [], Rest = L0
    ).

cl_ack_seps([C|T], R) :- ( cl_ack_space(C) ; C =:= 0', ), !, cl_ack_seps(T, R).
cl_ack_seps(L, L).

cl_ack_idtail([C|T], [C|Cs], R) :-
    ( C >= 0'A, C =< 0'Z ; C >= 0'0, C =< 0'9 ), !,
    cl_ack_idtail(T, Cs, R).
cl_ack_idtail(L, [], L).

%% The rest of the line, blanks at its end dropped.
cl_ack_line(L, Line) :- cl_ack_upto_nl(L, Cs), cl_trim(Cs, Line).

cl_ack_upto_nl([], []) :- !.
cl_ack_upto_nl([10|_], []) :- !.
cl_ack_upto_nl([C|T], [C|R]) :- cl_ack_upto_nl(T, R).

%% cl_acknowledge(+File, +Codes, +Acks, +Findings, -Kept, -NAck) is det.
%% The findings no acknowledgement covers, then a U1 for each acknowledgement
%% with no reason and for each ID one names that its line does not render.
cl_acknowledge(_, _, [], Fs, Fs, 0) :- !.
cl_acknowledge(File, Codes, Acks, Fs, Kept, NAck) :-
    findall(F, ( member(F, Fs), \+ cl_acked(F, Acks) ), Kept0),
    length(Fs, NF), length(Kept0, NK), NAck is NF - NK,
    findall(U, cl_ack_unused(File, Codes, Acks, Fs, U), Us),
    append(Kept0, Us, Kept).

cl_acked(cl_finding(_, Line, _, Rule, _, Id, _, _, _), Acks) :-
    cl_ack_key(Rule, Id, Key),
    member(ack(_, _, Line, Ids, Why), Acks),
    Why \== none,
    memberchk(Key, Ids), !.

cl_ack_key(Rule, none, Key) :- !, upcase_atom(Rule, Key).
cl_ack_key(_, Id, Id).

cl_ack_unused(File, Codes, Acks, _, U) :-
    member(ack(Off, _, _, Ids, none), Acks),
    cl_join(Ids, ' ', Named),
    format(atom(Msg), "`cocolint: ~w' gives no reason. An acknowledgement claims the form is meant; the reason, after `--', is the argument for it, and without one this excuses nothing.", [Named]),
    cl_finding_off(File, Codes, Off, u1, none, Msg, 'say why after --', none, U).
cl_ack_unused(File, Codes, Acks, Fs, U) :-
    member(ack(Off, _, Covers, Ids, Why), Acks),
    Why \== none,
    member(Key, Ids),
    \+ ( member(cl_finding(_, Covers, _, Rule, _, Id, _, _, _), Fs),
         cl_ack_key(Rule, Id, Key) ),
    format(atom(Msg), "`cocolint: ~w' acknowledges no ~w finding on line ~w. The finding it was written for has gone, and an acknowledgement left behind would excuse the next one.", [Key, Key, Covers]),
    cl_finding_off(File, Codes, Off, u1, none, Msg, 'delete it', none, U).

%% ======================================================================
%% ---- findings ---------------------------------------------------------
%% ======================================================================

%% cl_finding(File, Line, Col, Rule, Severity, TrapId, Msg, Fix, Cite)

cl_finding(File, at(_, Line, Col, _), Rule, Id, Msg, Fix, Cite,
           cl_finding(File, Line, Col, Rule, Sev, Id, Msg, Fix, Cite)) :-
    cl_severity(Rule, Sev).

cl_finding_at(File, _, Span, Rule, Id, Msg, Fix, Cite, F) :-
    cl_finding(File, Span, Rule, Id, Msg, Fix, Cite, F).

%% An offset rather than a span: S1 and A1 point INTO a clause, not at it.
cl_finding_off(File, Codes, Off, Rule, Id, Msg, Fix, Cite,
               cl_finding(File, Line, Col, Rule, Sev, Id, Msg, Fix, Cite)) :-
    cl_severity(Rule, Sev),
    cc_line_col(Codes, Off, Line, Col).

cl_sort_findings(Fs, Sorted) :-
    findall(L-C-F,
            ( member(F, Fs), F = cl_finding(_, L, C, _, _, _, _, _, _) ),
            Keyed),
    keysort(Keyed, KS),
    findall(F, member(_-_-F, KS), Sorted).

%% ---- rendering --------------------------------------------------------
%%
%% BYTE-IDENTICAL TO THE PYTHON IT REPLACES, because the suite pins the output
%% and a cosmetic difference would read as a behavioural one.
%%
%%     path:LINE:COL SEVERITY RULE message
%%         fix: ...
%%         see: ...
cl_render(cl_finding(File, Line, Col, Rule, Sev, _, Msg, Fix, Cite)) :-
    cl_relative(File, Rel),
    upcase_atom(Sev, SevU),
    upcase_atom(Rule, RuleU),
    format("~w:~w:~w ~w ~w ~w~n", [Rel, Line, Col, SevU, RuleU, Msg]),
    ( Fix == none -> true ; format("    fix: ~w~n", [Fix]) ),
    ( Cite == none -> true ; format("    see: ~w~n", [Cite]) ).

%% THE PATH IS PRINTED RELATIVE TO THE REPOSITORY ROOT, and cocolog has
%% neither relative_file_name/3 nor directory_file_path/3 -- both confirmed
%% absent from tier-1 library(files) -- so it is a prefix strip. $COCOLOG_ROOT
%% names the root when the caller knows it; otherwise the path is printed as
%% given, which is what a human running the tool by hand typed anyway.
cl_relative(File, Rel) :-
    (   getenv('COCOLOG_ROOT', Root),
        atom_concat(Root, '/', Prefix),
        atom_concat(Prefix, Rel0, File)
    ->  Rel = Rel0
    ;   Rel = File
    ).

%% ======================================================================
%% ---- the entry points -------------------------------------------------
%% ======================================================================

%% cl_main is semidet.
%% Reads $COCO_LINT_FILES, one path per line. THE ENVIRONMENT RATHER THAN A
%% GOAL TERM: cocolog has no argv -- current_prolog_flag/2 answers `executable'
%% and nothing else -- so the alternative is a goal the shell has to quote,
%% and a path with a space in it breaks that.
cl_main :-
    getenv('COCO_LINT_FILES', ListFile),
    read_file_to_codes(ListFile, Codes),
    cl_lines(Codes, Lines),
    findall(F, ( member(L, Lines), atom_codes(F, L) ), Files),
    cl_lint(Files).

%% cl_lint(+Files) is semidet.
%% FAILS when there is a HARD finding, and that is the exit code. `cocolog
%% -q --local run FILE GOAL' exits 1 with empty stderr when the goal fails --
%% verified -- so no halt is needed; lint.sh passes -q, as without it a goal
%% that fails says `ERROR: -g cl_main: false' (3.63.0, swipl's -g).
cl_lint(Files0) :-
    findall(F, ( member(F, Files0), \+ cl_vendored(F) ), Files),
    length(Files0, NF0), length(Files, NF1), NVend is NF0 - NF1,
    cl_manifest(Files, Manifest),
    findall(File-r(Fs, K, Imps, Incs), ( member(File, Files), cl_file(File, [], Fs, K, Imps, Incs) ), Rs),
    cl_units(Rs, Units),
    findall(Fs-K, ( member(u(_, Ms), Units), member(m(_, Fs, K), Ms) ), PerFile),
    findall(Fs, member(Fs-_, PerFile), FsLists),
    append(FsLists, Findings0),
    findall(K, member(_-K, PerFile), Ks),
    sum_list(Ks, NAck),
    (   Manifest == yes
    ->  cl_rule_c2(Units, C2), append(Findings0, C2, Findings)
    ;   Findings = Findings0
    ),
    forall(member(F, Findings), cl_render(F)),
    ( Findings == [] -> true ; nl ),
    cl_count(Findings, hard, Hard),
    cl_count(Findings, warn, Warn),
    length(PerFile, NF),
    format("cocolint: ~w HARD, ~w WARN over ~w file(s)", [Hard, Warn, NF]),
    ( NAck =:= 0 -> true ; format(", ~w acknowledged", [NAck]) ),
    ( NVend =:= 0 -> true ; format(", ~w vendored and not read", [NVend]) ),
    nl,
    Hard =:= 0.

%% A VENDORED SWI FILE IS NOT LINTED, and the summary counts it. lib/swipl
%% holds SWI's own libraries, unmodified and never edited (lib/swipl/
%% README.md), and they are what the blocklist is READ FROM: build.pl takes
%% the tier-1 clause-defined names out of them, so linted against it every
%% head they define came back as colliding with itself -- 275 of the 280
%% findings over the eight, and the other five SWI's own idioms in SWI's
%% own code.
cl_vendored(File) :-
    cl_relative(File, Rel),
    atom_concat('lib/swipl/', _, Rel).

cl_manifest(_, Manifest) :-
    ( getenv('COCO_LINT_MANIFEST', _) -> Manifest = yes ; Manifest = no ).

cl_count(Fs, Sev, N) :-
    findall(x, ( member(cl_finding(_, _, _, _, Sev, _, _, _, _), Fs) ), Xs),
    length(Xs, N).

%% ======================================================================
%% ---- small helpers ----------------------------------------------------
%% ======================================================================

%% EVERY CLAUSE'S TEXT IN ONE WALK. Cutting each one with cc_drop/3 from the
%% start of the file is O(offset) per clause and therefore quadratic over the
%% file: library/html.pl's 396 clauses at an average offset of 24 KB is nine
%% and a half million list steps, and it measured as fourteen seconds on that
%% one file. The spans arrive in source order, so one walk serves them all --
%% the same fix cc_clauses_of/2 already makes for the head reader, missed here
%% because the three rules that wanted a clause's text each asked separately.
cl_zip([], [], []).
cl_zip([A|As], [B|Bs], [A-B|Cs]) :- cl_zip(As, Bs, Cs).

cl_texts([], _, []).
cl_texts(Clauses, Codes, Texts) :- cl_texts_(Clauses, 0, Codes, Texts).

cl_texts_([], _, _, []).
cl_texts_([cc_clause(at(Off, _, _, Len), _, _)|Cs], Pos, Codes, [T|Ts]) :-
    Skip is Off - Pos,
    cc_drop(Skip, Codes, Here),
    cc_take(Len, Here, T),
    cc_drop(Len, Here, Tail),
    Next is Off + Len,
    cl_texts_(Cs, Next, Tail, Ts).

%% library(NAME) inside a directive's text.
cl_library_arg(Text, Lib) :-
    append(_, Rest, Text),
    append("library(", After, Rest),
    !,
    cl_upto(After, 0'), Name),
    atom_codes(Lib, Name).

cl_upto([C|_], C, []) :- !.
cl_upto([C|T], Stop, [C|R]) :- cl_upto(T, Stop, R).

%% The FIRST span for each key, in source order: a predicate with six clauses
%% is one collision, reported where it starts.
cl_first_each(Pairs, First) :-
    findall(K, member(K-_, Pairs), Ks0),
    cl_dedup(Ks0, Ks),
    findall(K-S, ( member(K, Ks), once(member(K-S, Pairs)) ), First).

cl_dedup([], []).
cl_dedup([X|T], [X|R]) :- cl_del(T, X, T1), cl_dedup(T1, R).
cl_del([], _, []).
cl_del([X|T], X, R) :- !, cl_del(T, X, R).
cl_del([Y|T], X, [Y|R]) :- cl_del(T, X, R).

%% A TRAP A LIBRARY LIFTS: one whose premise a library the file loads makes
%% false, the file's own imports deciding and nothing else about the trap
%% moving. X2 was the one -- "the engine has no stream layer", lifted where
%% the file loaded library(stream), or library(websocket), which loads it --
%% and left the card at 3.66.0, when a first call of open/3 began loading
%% library(stream) by itself, as swipl's autoloader loads a library. No trap
%% is lifted now; a new one's lift is a clause here.
cl_trap_lifted(_, _) :- fail.

%% Which tier-2 libraries a file imports, by the name it loads each by --
%% `flow/chart' for library(flow/chart) -- which is what a blocklist entry
%% is keyed on (build.pl's bd_library_of/2). Through 1.10.13 an import was
%% keyed on its last segment and an entry on its file's base name, which
%% agreed only while every tier-2 library it read sat in library/ itself.
%%
%% AND A LIBRARY LOADED AS A GOAL IS AN IMPORT TOO. test/stream.pl loads
%% library(stream) inside catch/3 -- a case SKIPS when the module is not
%% built, where a directive would only report it and go on -- and the
%% seventy-seven X2 findings it drew were stream calls the library gave it.
%% A use_module or ensure_loaded of a library anywhere in the file's code
%% counts; one in a comment or a quote does not.
cl_imports(Pairs, Codes, Regions, Imports) :-
    findall(Lib,
            ( member(cc_clause(_, _, directive(D, _))-Text, Pairs),
              ( D == use_module ; D == ensure_loaded ),
              cl_library_arg(Text, Lib) ),
            Imports0),
    findall(Lib,
            ( cl_match(seq([bstart, alt([lit(use_module), lit(ensure_loaded)]),
                            ws, lit('('), ws, lit('library(')]),
                       Codes, Off, Len),
              \+ cc_in_region(Regions, Off, [quote, comment]),
              End is Off + Len,
              cc_drop(End, Codes, After),
              cl_upto(After, 0'), Name),
              atom_codes(Lib, Name) ),
            Imports1),
    append(Imports0, Imports1, Imports2),
    sort(Imports2, Imports).

cl_join([], _, '').
cl_join([X], _, A) :- !, ( atom(X) -> A = X ; term_to_atom(X, A) ).
cl_join([X|T], Sep, Out) :-
    cl_join(T, Sep, Rest),
    ( atom(X) -> XA = X ; term_to_atom(X, XA) ),
    atom_concat(XA, Sep, A1),
    atom_concat(A1, Rest, Out).

cl_lines([], []) :- !.
cl_lines(Codes, Lines) :- cl_lines_(Codes, [], Lines).
cl_lines_([], Acc, Out) :-
    !, ( Acc == [] -> Out = [] ; reverse(Acc, L), Out = [L] ).
cl_lines_([10|T], Acc, [L|Rest]) :-
    !, reverse(Acc, L), cl_lines_(T, [], Rest).
cl_lines_([C|T], Acc, Out) :- cl_lines_(T, [C|Acc], Out).
%% cl_match -- S1's patterns as TERMS, matched by a grammar.
%%
%% WHY NOT A REGEX. library(text) binds glibc's regcomp(REG_EXTENDED), and an
%% audit of what happens if the 17 S1 patterns are ported to it found six gaps,
%% three of them SILENT: \d becomes a literal `d'; lazy .*? compiles and is
%% greedy; lookaround and (?:...) fail with no error; [^\n] is read as "not
%% backslash, not n"; a pattern regcomp REJECTS is indistinguishable from one
%% that merely missed; and there are no flags at all. Worst of the lot for this
%% job: re_match/2 answers yes or no and re_first/3 answers WHAT matched, and
%% NOTHING answers WHERE -- while every finding this linter emits is a
%% file:line:col.
%%
%% A grammar has the offset for free, real alternation, real negation, and a
%% shortest-match quantifier. And a pattern becomes a TERM somebody can read
%% and argue with, which is the whole reason this repository exists.
%%
%%     cl_match(+Pattern, +Codes, -Offset, -Len)   nondet, leftmost first,
%%                                                 non-overlapping
%%
%% THE VOCABULARY, and it is deliberately small -- nine constructors covering
%% all seventeen patterns. A tenth would be a sign that a rule wants a real
%% parser and should be a rule of its own instead.
%%
%%     seq([P|Ps])       in order
%%     alt([P|Ps])       any, tried left to right
%%     lit(Atom)         literal text
%%     ws                zero or more layout            (\s*)
%%     oneof(Atom)       exactly one code from the set  ([abc])
%%     noneof(Atom, N)   N or more codes NOT in the set ([^abc]+), greedy
%%     someof(Atom, N)   N or more codes from the set   ([abc]+)
%%     exactly(N, Atom)  exactly N codes from the set   ([abc]{4})
%%     bstart            a word boundary before what follows   (\b)
%%     bend              a word boundary after what precedes   (\b)
%%     notword(Atom)     Atom does NOT start here, as a word   ((?!atom\b))
%%     bol               the start of the input                (^)
%%
%% WORD BOUNDARIES NEED THE PREVIOUS CODE, which a DCG does not have -- so the
%% matcher threads it. cl_at/4's first argument is the code before the current
%% position, or -1 at the start of input. That is the whole reason this is not
%% a plain phrase/3.

%% ---- the search ------------------------------------------------------

%% cl_match(+Pattern, +Codes, -Offset, -Len) is nondet.
%% Every match, leftmost first and NON-OVERLAPPING -- the next search resumes
%% at the end of the last match, which is what Python's finditer does and
%% therefore what the golden output was produced with. A zero-length match
%% advances by one, or the search would not terminate.
cl_match(P, Codes, Off, Len) :-
    cl_first(P, Set),
    cl_search(P, Set, Codes, -1, 0, Off, Len).

cl_search(P, Set, Codes, Prev, Pos, Off, Len) :-
    Codes = [C|T],
    (   cl_first_ok(Set, C),
        cl_at(P, Prev, Codes, Rest)
    ->  cl_len(Codes, Rest, L0),
        (   Off = Pos, Len = L0
        ;   Skip is max(L0, 1),
            cl_advance(Skip, Codes, Prev, Rest1, Prev1),
            Pos1 is Pos + Skip,
            cl_search(P, Set, Rest1, Prev1, Pos1, Off, Len)
        )
    ;   Pos1 is Pos + 1,
        cl_search(P, Set, T, C, Pos1, Off, Len)
    ).

%% How many codes the match consumed: the difference between two suffixes of
%% one list. Walking to the shorter one is O(match length), not O(file).
cl_len(Codes, Rest, N) :- cl_len_(Codes, Rest, 0, N).
cl_len_(L, R, N, N) :- L == R, !.
cl_len_([], _, N, N) :- !.
cl_len_([_|T], R, N0, N) :- N1 is N0 + 1, cl_len_(T, R, N1, N).

cl_advance(0, L, P, L, P) :- !.
cl_advance(_, [], P, [], P) :- !.
cl_advance(N, [C|T], _, R, P) :- N1 is N - 1, cl_advance(N1, T, C, R, P).

%% ---- the first-code set, which is what makes the search affordable ----
%%
%% NAIVELY THE SEARCH IS SEVENTEEN FULL ATTEMPTS PER BYTE, and measured that
%% was four seconds on a 26 KB file -- the dominant cost of the whole linter.
%% Every pattern here begins with something that fixes its first code (a
%% literal, a character set, or an alternation of those), so the search can
%% skip any offset whose code no such pattern could start at. cl_first/2
%% computes that set once per pattern; `any' means it could not be determined
%% and the search falls back to trying at every position, which is correct but
%% slow -- so a pattern that answers `any' is a pattern worth rewriting.
%%
%% ZERO-WIDTH ITEMS ARE TRANSPARENT: bstart, bend, bol and notword consume
%% nothing, so the first code is whatever follows them. `ws' and a noneof with
%% a minimum of zero can match empty, so they are transparent too -- but their
%% own set has to be unioned in, because they can also match one code.

cl_first(lit(A), Set) :- !, atom_codes(A, [C|_]), Set = [C].
cl_first(oneof(A), Set) :- !, atom_codes(A, Set).
cl_first(someof(A, N), Set) :- N > 0, !, atom_codes(A, Set).
cl_first(exactly(N, A), Set) :- N > 0, !, atom_codes(A, Set).
%% A ZERO-WIDTH ALTERNATIVE CONTRIBUTES NO CODE OF ITS OWN. H1, while it was a
%% pattern, began alt([bol, oneof(...)]) -- `at the start of input, or after
%% one of these' -- and reading bol as an unknown made the whole alternation
%% `any', which made the UNION `any', which turned the gate off entirely and
%% cost more than it saved. bol contributes nothing; what follows the
%% alternation does.
cl_first(alt(Ps), Set) :- !,
    findall(P, ( member(P, Ps), \+ cl_zero_width(P) ), Real),
    cl_first_alt(Real, Sets),
    cl_union(Sets, Set).
cl_first(seq(Ps), Set) :- !, cl_first_seq(Ps, Set).
cl_first(_, any).

cl_first_alt([], []).
cl_first_alt([P|Ps], [S|Ss]) :- cl_first(P, S), cl_first_alt(Ps, Ss).

%% A leading zero-width or possibly-empty item does not fix the first code,
%% so keep looking -- and for a possibly-empty one, union what it could match.
cl_first_seq([], any).
cl_first_seq([P|Ps], Set) :-
    (   cl_zero_width(P)
    ->  cl_first_seq(Ps, Set)
    ;   cl_maybe_empty(P)
    ->  cl_first(P, S1), cl_first_seq(Ps, S2), cl_union([S1, S2], Set)
    ;   cl_first(P, Set)
    ).

cl_zero_width(bstart).
cl_zero_width(bend).
cl_zero_width(bol).
cl_zero_width(notword(_)).

cl_maybe_empty(ws).
cl_maybe_empty(noneof(_, 0)).
cl_maybe_empty(someof(_, 0)).
cl_maybe_empty(exactly(0, _)).
%% An alternation with a zero-width branch can match nothing, so the codes
%% after it are also possible first codes.
cl_maybe_empty(alt(Ps)) :- member(P, Ps), ( cl_zero_width(P) ; cl_maybe_empty(P) ), !.

cl_union(Sets, any) :- member(any, Sets), !.
cl_union(Sets, Set) :- append(Sets, All), sort(All, Set).

cl_first_ok(any, _) :- !.
cl_first_ok(Set, C) :- memberchk(C, Set).

%% ---- the literal prefix, which is the rest of the saving ---------------
%%
%% NINE OF THE SEVENTEEN BEGIN WITH A LITERAL WORD, and one of them is
%% `current_prolog_flag' -- nineteen characters that the matcher was walking
%% into at every letter in the file before failing. cl_prefix/2 pulls that
%% literal out so the search can reject a position with one unification
%% against the code list instead of an attempt at the whole pattern.
%%
%% The eight that begin with an alternation get no prefix and are tried in
%% full -- but they fail on their second item, so they were never the cost.
cl_prefix(P, Pre) :- cl_prefix_(P, Pre), !.
cl_prefix(_, []).

cl_prefix_(lit(A), Cs) :- atom_codes(A, Cs).
cl_prefix_(seq([P|Ps]), Cs) :-
    (   cl_zero_width(P)
    ->  cl_prefix_(seq(Ps), Cs)
    ;   cl_prefix_(P, Cs)
    ).

cl_prefix_ok([], _) :- !.
cl_prefix_ok(Pre, Codes) :- append(Pre, _, Codes).

%% ---- the matcher -----------------------------------------------------
%%
%% cl_at(+Pattern, +Prev, +Codes, -Rest) is nondet.
%% PREV is the code before CODES, or -1 at the start of input. FIRST-ARGUMENT
%% INDEXING carries the dispatch: every constructor is a distinct functor, so
%% no cut is needed to choose between them and none is written.

cl_at(seq([]), _, Cs, Cs).
cl_at(seq([P|Ps]), Prev, Cs, Rest) :-
    cl_at(P, Prev, Cs, Mid),
    cl_len(Cs, Mid, N),
    (   N =:= 0
    ->  Prev1 = Prev
    ;   cl_last_consumed(Cs, N, Prev1)
    ),
    cl_at(seq(Ps), Prev1, Mid, Rest).

cl_at(alt([P|_]), Prev, Cs, Rest) :- cl_at(P, Prev, Cs, Rest).
cl_at(alt([_|Ps]), Prev, Cs, Rest) :- cl_at(alt(Ps), Prev, Cs, Rest).

cl_at(lit(A), _, Cs, Rest) :-
    atom_codes(A, Lit),
    append(Lit, Rest, Cs).

cl_at(ws, _, Cs, Rest) :- cl_ws_run(Cs, Rest).

cl_at(oneof(A), _, [C|Rest], Rest) :-
    atom_codes(A, Set),
    memberchk(C, Set).

cl_at(noneof(A, N), _, Cs, Rest) :-
    atom_codes(A, Set),
    cl_run_not(Cs, Set, 0, Got, Rest),
    Got >= N.

cl_at(someof(A, N), _, Cs, Rest) :-
    atom_codes(A, Set),
    cl_run_in(Cs, Set, 0, Got, Rest),
    Got >= N.

cl_at(exactly(N, A), _, Cs, Rest) :-
    atom_codes(A, Set),
    cl_take_in(N, Cs, Set, Rest).

%% A WORD BOUNDARY IS A CHANGE, not a character. bstart looks BACK at the code
%% before the position; bend looks FORWARD at the one after, without consuming
%% it. -1 stands for the edge of the input, which counts as a non-word code --
%% so `\bfoo' matches at offset 0 and `foo\b' matches at end of file.
cl_at(bstart, Prev, Cs, Cs) :-
    \+ cl_word_code(Prev),
    Cs = [C|_],
    cl_word_code(C).

cl_at(bend, Prev, Cs, Cs) :-
    cl_word_code(Prev),
    (   Cs = [C|_]
    ->  \+ cl_word_code(C)
    ;   true
    ).

cl_at(bol, Prev, Cs, Cs) :- Prev =:= -1.

%% notword(A): A does not start here AS A WORD. `(?!executable\b)' must not
%% fire on `executables', which is why the boundary is part of the test and not
%% just the literal.
cl_at(notword(A), _, Cs, Cs) :-
    \+ ( atom_codes(A, Lit),
         append(Lit, After, Cs),
         (   After = [C|_]
         ->  \+ cl_word_code(C)
         ;   true
         ) ).

%% The code the pattern last consumed, for the next item's boundary test.
cl_last_consumed(Cs, N, C) :- N1 is N - 1, cl_nth_code(N1, Cs, C).
cl_nth_code(0, [C|_], C) :- !.
cl_nth_code(N, [_|T], C) :- N1 is N - 1, cl_nth_code(N1, T, C).

cl_word_code(C) :- integer(C), C >= 0'a, C =< 0'z.
cl_word_code(C) :- integer(C), C >= 0'A, C =< 0'Z.
cl_word_code(C) :- integer(C), C >= 0'0, C =< 0'9.
cl_word_code(0'_).

%% GREEDY WITH BACKTRACKING, which is what a regex quantifier is and what
%% [^\n]* in R1 needs: it must give ground so the `)' after it can match.
cl_run_not(Cs, Set, N0, N, Rest) :-
    Cs = [C|T],
    \+ memberchk(C, Set),
    N1 is N0 + 1,
    cl_run_not(T, Set, N1, N, Rest).
cl_run_not(Cs, _, N, N, Cs).

cl_run_in(Cs, Set, N0, N, Rest) :-
    Cs = [C|T],
    memberchk(C, Set),
    N1 is N0 + 1,
    cl_run_in(T, Set, N1, N, Rest).
cl_run_in(Cs, _, N, N, Cs).

cl_take_in(0, Cs, _, Cs) :- !.
cl_take_in(N, [C|T], Set, Rest) :-
    memberchk(C, Set),
    N1 is N - 1,
    cl_take_in(N1, T, Set, Rest).

%% Layout is the six ASCII codes cocolog's own reader treats as layout.
cl_ws_run([C|T], Rest) :- cl_layout(C), !, cl_ws_run(T, Rest).
cl_ws_run(Cs, Cs).

cl_layout(32). cl_layout(9). cl_layout(10). cl_layout(13). cl_layout(12).
cl_layout(11).

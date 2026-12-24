%% The string type: SWI's, as a cell tag in the engine.
%%
%% WHAT IS BEING CHECKED IS THAT IT IS A TYPE, not that a handful of
%% predicates answer. A string that were secretly an atom would pass every
%% conversion test and fail the three that matter: it must not BE an atom, it
%% must carry a NUL, and it must sit between atom and compound in the standard
%% order. Those three are the reason SWI has the type and the reason cocolog
%% now does.
%%
%%     cocolog -s test/string.pl        from the checkout root
%%
%% ONE PROCESS FOR EVERY CHECK. This was test/string.sh, forty
%% cocolog invocations at ~120 ms each, 4.9 s for the case; it is under a
%% second now. The questions are the same and the answers are read as
%% terms rather than grepped out of a pipe. The double_quotes checks that
%% need a FILE still take a child each, because what they pin is what
%% `cocolog run FILE main' makes of that file's own "ab" -- a one-goal
%% query can never see its own flag change, and neither can a clause that
%% was read before the flag was.

:- use_module('test/prelude.pl').

main :-
    scratch(D),
    types, nul, order, conversions, concat_modes, splitting, substrings, code_lists,
    writer, indexed, flag_files(D), flag_modules(D), char_lists, refused(D),
    shl(['rm -rf ', D]),
    checks_done.

%% ---- it is a TYPE, not an atom in disguise -------------------------------
types :-
    yes_no((atom_string(a, S), string(S)), A1),
    check('string/1 is true of one', A1, yes),
    yes_no(string(a), A2),
    check('and false of the atom', A2, no),
    yes_no((atom_string(a, S3), atom(S3)), A3),
    check('a string is not an atom', A3, no),
    yes_no((atom_string(a, S4), is_list(S4)), A4),
    check('nor a list', A4, no),
    yes_no((atom_string(a, S5), S5 == a), A5),
    check('nor equal to its atom', A5, no).

%% ---- the NUL, which is the whole reason the type exists -------------------
%%
%% The same three bytes: a 3-character STRING and a 1-character ATOM, because
%% an atom is a NUL-terminated name in a table and stops at the first one.
nul :-
    answer((string_codes(S1, [0'a, 0, 0'b]), string_length(S1, N1)), N1, G1),
    check('a string carries a NUL', G1, 3),
    answer((atom_codes(A2, [0'a, 0, 0'b]), atom_length(A2, N2)), N2, G2),
    check('the same bytes as an atom stop', G2, 1),
    answer((string_codes(S3, [0'a, 0, 0'b]), string_codes(S3, C3), length(C3, N3)), N3, G3),
    check('and the codes come back whole', G3, 3).

%% ---- the standard order is SWI's ------------------------------------------
order :-
    %% every string before every atom, `[]' among them, as swipl 9.0.4's is
    %% (5.0.0; through 4.10.0 an atom came first)
    yes_no((atom_string(z, S1), compare(<, S1, a), compare(<, S1, [])), A1),
    check('string < atom', A1, yes),
    answer((atom_string(z, S5), msort([a, S5, 1, f(x), [], S5], L5), L5 = [_, S6, S7|T5], S6 == S5, S7 == S5), T5, G5),
    check('  in a sort', G5, [[], a, f(x)]),
    yes_no((atom_string(a, S2), compare(<, S2, f(1))), A2),
    check('string < compound', A2, yes),
    yes_no((atom_string(a, S3), compare(<, 1, S3)), A3),
    check('number < string', A3, yes),
    yes_no((atom_string(x, X), atom_string(x, Y), X == Y), A4),
    check('== is by bytes, not by identity', A4, yes).

%% ---- the conversions -------------------------------------------------------
conversions :-
    answer((atom_string(hello, S1), atom_string(A1, S1)), A1, G1),
    check('atom_string both ways', G1, hello),
    answer(number_string(N2, "3.5"), N2, G2),
    check('number_string parses', G2, 3.5),
    answer((string_concat(a, b, S3), atom_string(A3, S3)), A3, G3),
    check('string_concat', G3, ab),
    answer((string_upper('aBc', S4), atom_string(A4, S4)), A4, G4),
    check('string_upper', G4, 'ABC'),
    yes_no((term_string(T5, "g(2)"), T5 = g(2)), A5),
    check('term_string reads back', A5, yes).

%% ---- atom_concat/3 and string_concat/3, every mode ------------------------
%%
%% Since 2.5.0 both are CLAUSES over a C helper, so all three modes answer
%% and (-,-,+) enumerates, as SWI's do; through 2.4.1 they were C builtins
%% with the concatenate mode and, for atom_concat alone, two splits. The
%% enumeration order is SWI's: the shortest left part first.
concat_modes :-
    answer(atom_concat(foo, bar, A1), A1, foobar),
    check('atom_concat/3 concatenates', A1, foobar),
    answer(atom_concat(psi_, A2, psi_valid), A2, valid),
    check('atom_concat/3 splits off a prefix', A2, valid),
    answer(atom_concat(A3, valid, psi_valid), A3, psi_),
    check('atom_concat/3 splits off a suffix', A3, psi_),
    answer(atom_concat(abc, A4, abc), A4, ''),
    check('atom_concat/3 leaves nothing over', A4, ''),
    answer(atom_concat('', A5, abc), A5, abc),
    check('atom_concat/3 takes nothing off', A5, abc),
    findall(X6-Y6, atom_concat(X6, Y6, ab), L6),
    check('atom_concat/3 enumerates every split, shortest left first', L6,
          [''-ab, a-b, ab-'']),
    yes_no(atom_concat(psi_, _, zeta_valid), N7),
    check('atom_concat/3 refuses a wrong prefix', N7, no),
    yes_no(atom_concat(_, xyz, psi_valid), N8),
    check('atom_concat/3 refuses a wrong suffix', N8, no),
    string_codes(S9, "ab"), string_codes(S9a, "a"), string_codes(S9b, "b"),
    answer((string_concat(S9a, S9b, S10), atom_string(A10, S10)), A10, ab),
    check('string_concat/3 concatenates', A10, ab),
    answer((string_concat(S9a, S11, S9), atom_string(A11, S11)), A11, b),
    check('string_concat/3 splits off a prefix', A11, b),
    answer((string_concat(S12, S9b, S9), atom_string(A12, S12)), A12, a),
    check('string_concat/3 splits off a suffix', A12, a),
    answer((string_concat(S9, S14, S9), atom_string(A14, S14)), A14, ''),
    check('string_concat/3 leaves nothing over', A14, ''),
    answer((string_concat(S15, S9, S9), atom_string(A15, S15)), A15, ''),
    check('string_concat/3 takes nothing off', A15, ''),
    string_codes(S16, "x"),
    yes_no(string_concat(S16, _, S9), N16),
    check('string_concat/3 refuses a wrong prefix', N16, no),
    yes_no(string_concat(_, S16, S9), N17),
    check('string_concat/3 refuses a wrong suffix', N17, no),
    findall(X13-Y13, string_concat(X13, Y13, S9), L13),
    maplist(concat_pair_atoms, L13, L13b),
    check('string_concat/3 enumerates every split, shortest left first', L13b,
          [''-ab, a-b, ab-'']).

concat_pair_atoms(S-A, X-Y) :-
    atom_string(X, S), atom_string(Y, A).

%% ---- split_string, including the two rules everybody trips over -----------
splitting :-
    answer((split_string("a,b,c", ",", "", P1), length(P1, N1)), N1, G1),
    check('split_string counts the fields', G1, 3),
    answer((split_string("a,,b", ",", "", P2), length(P2, N2)), N2, G2),
    check('an empty field is a field', G2, 3),
    answer((split_string("abc", "", "", P3), length(P3, N3)), N3, G3),
    check('no separators means one field', G3, 1),
    answer((split_string("  ab  ", "", " ", [S4]), atom_string(A4, S4)), A4, G4),
    check('padding is stripped', G4, ab),
    % SWI's rule when the pad holds a separator (1.13.1), each answer swipl
    % 9.0.4's: the pad is skipped before a field, separators with it
    answer((split_string("/home//jan///nice/path", "/", "/", P5), maplist(atom_string, A5, P5)), A5, G5),
    check('a separator that is also a pad: a run of them is one cut (SWI''s own example)', G5,
          [home, jan, nice, path]),
    answer((split_string("/home//jan///nice/path", "/", "", P6), maplist(atom_string, A6, P6)), A6, G6),
    check('and with no pad every separator cuts', G6, ['', home, '', jan, '', '', nice, path]),
    answer((split_string("  a b  ", " ", " ", P7), maplist(atom_string, A7, P7)), A7, G7),
    check('words at a space with a space for the pad: no empty field at either end', G7, [a, b]),
    answer((split_string("   ", " ", " ", P8), maplist(atom_string, A8, P8)), A8, G8),
    check('a string all pad is one empty field', G8, ['']),
    answer((split_string("a, ,b", ",", " ", P9), maplist(atom_string, A9, P9)), A9, G9),
    check('a separator that is no pad keeps the field after it', G9, [a, '', b]),
    answer((split_string(",aab", ",a", "a", P10), maplist(atom_string, A10, P10)), A10, G10),
    check('and skips no pad when another separator follows it at once', G10, ['', '', b]).

%% ---- sub_string/5 backtracks, which is why it is a clause ------------------
%% What is given chooses the walk, as swipl's sub_text() chooses it (3.58.2):
%% two of Before, Length and After given walk nothing, so each such call
%% costs the same on ten characters as on ten thousand -- through 3.58.1
%% Length and After walked every place, and sub_string/5 every place a list
%% of codes from the start -- and Before and Length given cost eight
%% inferences from one statistics/2 to the next, where a walk of the Length
%% given would cost two more.
substrings :-
    answer((findall(B-L, sub_string(hello, B, L, _, _), All), length(All, N1)), N1, G1),
    check('sub_string enumerates', G1, 21),
    answer(sub_string(hello, B2, _, _, ell), B2, G2),
    check('and finds a known substring', G2, 1),
    st_text(10, T10), st_text(10000, T10k),
    findall(P-M, ( member(P, [sub_atom, sub_string]), st_two_given(M),
                   st_cost(P, T10, M, C10), st_cost(P, T10k, M, C10k), C10 \== C10k ), L3),
    check('two of Before, Length and After given walk nothing', L3, []),
    findall(P4-C4, ( member(P4, [sub_atom, sub_string]), st_cost(P4, T10, [1, 2, _, _], C4) ), L4),
    check('and Before and Length given are eight inferences', L4, [sub_atom-8, sub_string-8]).

%% the modes that give two of Before, Length and After, a Sub with them
st_two_given([1, 2, _, _]).
st_two_given([_, 2, 3, _]).
st_two_given([1, _, 3, _]).
st_two_given([1, _, _, xx]).
st_two_given([_, _, 3, xx]).
st_text(N, A) :- length(L, N), maplist(=(0'x), L), atom_codes(A, L).
%% each call takes the mode afresh: the first call's answer bound the
%% mode's own variables, and the second, all given and wrong for the
%% longer text, failed and dropped the mode from the check
st_cost(P, T, M, I) :-
    copy_term(M, [B, L, A, S]),
    G =.. [P, T, B, L, A, S],
    statistics(inferences, I0), once(G), statistics(inferences, I1), I is I1 - I0.

%% ---- A CODE LIST IS TEXT TO SOME, AND NOT TO OTHERS: swipl's rule ---------
%%
%% `double_quotes' is `codes', so "hello" IS [104,101,108,108,111]. Before
%% these accepted a code list, string_length("hello", N) answered 21 -- the
%% length of the list written out -- which is a silent wrong answer. swipl's
%% string_length/2 takes the list as text; its string_concat/3,
%% string_upper/2 and sub_string/5 take only atomic text and raise for one
%% (3.0.0; through 2.16 cocolog took the list as text there too). Each ball
%% below is swipl 9.0.4's, its context too.
code_lists :-
    answer(string_length("hello", N1), N1, G1),
    check('a code list is text to string_length/2', G1, 5),
    answer(string_concat("a", "b", _), x, G3), raised(G3, R3),
    check('and not to string_concat/3', R3,
          type_error(atomic, [97])-(system:string_concat/3)),
    answer(string_upper("aBc", _), x, G4), raised(G4, R4),
    check('nor to string_upper/2', R4,
          type_error(atomic, [97, 66, 99])-(system:string_upper/2)),
    answer(sub_string("hello", _, _, _, _), x, G5), raised(G5, R5),
    check('nor to sub_string/5', R5,
          type_error(string, [104, 101, 108, 108, 111])-(system:sub_string/5)),
    answer(sub_string(hello, _, _, _, "ell"), x, G6), raised(G6, R6),
    check('in its last argument either', R6,
          type_error(string, [101, 108, 108])-(system:sub_string/5)),
    %% and what has NOT changed
    yes_no(string("abc"), A2),
    check('a double-quoted literal is codes', A2, no).

%% what an answer raised: its error and the predicate its context names,
%% or the answer as it came when it is anything else
raised(error(error(E, Ctx)), E-P) :- nonvar(Ctx), Ctx = context(P, _), !.
raised(G, G).

%% ---- the writer ------------------------------------------------------------
writer :-
    answer((sub_string(hello, 1, 3, _, S1), format(atom(A1), "~q", [S1])), A1, G1),
    check('quoted, it writes in quotes', G1, '"ell"'),
    answer((sub_string(hello, 1, 3, _, S2), format(atom(A2), "~w", [S2])), A2, G2),
    check('unquoted, it writes its text', G2, ell).

%% ---- a clause is found by a string first argument (1.8.36) ---------------
%%
%% THE INDEX KEYED A STRING BY ITS TABLE SLOT, and every string -- even one
%% read from the same literal -- has a slot of its own, so a clause whose
%% first argument was a string was found by nothing: `p("ab", X)' failed
%% against `p("ab", one)' written in the same file, where SWI finds it. A
%% string keys as 0 now, as a float does, and unification decides by bytes.
%% 1.8.35 fails the first two.
indexed :-
    answer((atom_string(ab, S1), assertz(str_key(S1, one)),
            atom_string(ab, T1), str_key(T1, X1)), X1, G1),
    check('a clause is found by an equal string', G1, one),
    answer((atom_string(cd, S2), assertz(str_key(S2, two)),
            atom_string(cd, T2), findall(X2, str_key(T2, X2), L2)), L2, G2),
    check('and only by an equal one', G2, [two]),
    yes_no(str_key(ab, _), A3),
    check('an atom of the same text is not one', A3, no).

%% ---- double_quotes, all four of SWI's values -------------------------------
%%
%% THESE NEED FILES, not a goal. The flag takes effect for the REST OF THE
%% CONSULT and not for the directive's own term -- the term is already read by
%% the time the directive runs -- so a one-goal query can never see its own
%% flag change, and a clause of this file was read under `codes' before any
%% of these ran. That is SWI's order too.
%%
%% Each file asks what its own "ab" turned out to BE, and reads the flag back
%% through current_prolog_flag/2, so a flag that were set without changing the
%% reader (or a reader changed without the flag following) fails here. Each
%% is a child `cocolog run FILE main', because the claim is about a consult.
flag_files(D) :-
    dq(D, codes, G1),  check('codes is the default', G1, answer(codes/codes)),
    dq(D, chars, G2),  check('chars makes one-char atoms', G2, answer(chars/chars)),
    dq(D, atom, G3),   check('atom makes an atom', G3, answer(atom/atom)),
    dq(D, string, G4), check('string makes a string', G4, answer(string/string)),
    %% A FILE WITH NO DIRECTIVE IS UNCHANGED, which is what makes the default
    %% a default rather than whatever the last file to run happened to ask for.
    atom_concat(D, '/plain.pl', Plain),
    fixture(Plain,
            [ 'main :- X = "ab",',
              '        ( string(X) -> T = string ; is_list(X) -> T = codes ; T = other ),',
              '        format("answer(~w)~n", [T]).' ]),
    sh_join(['run ', Plain, ' main'], Args5),
    cocolog_answer(Args5, G5),
    check('a file that asks for nothing', G5, answer(codes)).

dq(D, Value, Got) :-
    sh_join([D, '/dq-', Value, '.pl'], File),
    sh_join([':- set_prolog_flag(double_quotes, ', Value, ').'], Directive),
    fixture(File,
            [ Directive,
              'main :- X = "ab",',
              '        ( string(X) -> T = string ; atom(X) -> T = atom',
              '        ; X = [a,b] -> T = chars ; is_list(X) -> T = codes ; T = other ),',
              '        current_prolog_flag(double_quotes, F),',
              '        format("answer(~w/~w)~n", [T, F]).' ]),
    sh_join(['run ', File, ' main'], Args),
    cocolog_answer(Args, Got).

%% THE FLAG IS PER-MACHINE AND A MODULE LOAD PUTS IT BACK. A module that
%% sets it gets what it asked for -- its own "ab" is a string -- and the
%% goal that loaded it does not: coco_module_load (lib/module.cicili) forces
%% `codes' across the consult and restores the caller's value after, so the
%% vendored SWI libraries in lib/swipl, written for codes, read their own
%% text right whatever a program set before them. The third check is the one
%% the .sh never made and the one that found the guard in the wrong place:
%% a library loaded AS A GOAL after such a module used to fail with "its
%% clauses would not consult", because the guard sat on the ask-time hook
%% only and a runtime use_module never passed it.
flag_modules(D) :-
    atom_concat(D, '/mod.pl', Mod),
    fixture(Mod,
            [ ':- set_prolog_flag(double_quotes, string).',
              'mine(X) :- X = "ab".' ]),
    yes_no((use_module(Mod), mine(X), string(X)), A1),
    check('a module got what it asked for', A1, yes),
    answer(current_prolog_flag(double_quotes, F2), F2, G2),
    check('and the goal that loaded it kept its own flag', G2, codes),
    answer((use_module(library(json)), json_atom(json([a-1]), J)), J, G3),
    check('so a library loaded after it still reads codes', G3, '{"a":1}').

%% A CHAR LIST IS TEXT, which is what makes the flag usable at all rather than
%% merely settable. Under `chars' a file's own format strings are lists of
%% one-character atoms, and BOTH text seams took only codes: format/2 raised
%% type_error(text, [a,n,s,...]) from the format call itself, and every string
%% builtin fell through to writing the term out -- string_length("ab", N)
%% answering 5, the same silent wrong answer as the code-list case above.
%% A LIST IS CODES OR CHARACTERS BY ITS FIRST ELEMENT, to string_length/2 as
%% to swipl's (2.16.1): through 2.16.0 a list mixing the two was text too.
char_lists :-
    answer(format(atom(A1), ['~', w], [ab]), A1, G1),
    check('a char list is text to format', G1, ab),
    answer(string_length([a, b], N2), N2, G2),
    check('and to the string builtins', G2, 2),
    answer(string_length([a, 0'b], N3), N3, G3),
    ( G3 = error(error(F3, _)) -> true ; F3 = G3 ),
    check('a mixed list is not', F3, type_error(character, 98)).

%% A VALUE THAT IS NOT ONE OF THE FOUR IS REFUSED BY NAME, and the refusal is
%% reported where the file is read -- a flag nodded at and not honoured makes
%% every "..." in the file mean something other than it says. A child, because
%% the report is on the loader's stderr.
refused(D) :-
    atom_concat(D, '/bad.pl', Bad),
    fixture(Bad,
            [ ':- set_prolog_flag(double_quotes, banana).',
              'main :- true.' ]),
    sh_join(['run ', Bad, ' main'], Args),
    cocolog_out(Args, Out),
    (   re_match('takes codes, chars, atom or string', Out) -> R = yes ; R = no ),
    check('a fifth value is refused', R, yes).

%  open_string/2, read_string/3,5 and read_term/2,3's options, swipl 9.0.4's
%  (cocolog 4.10.0). The case holds:
%  - a stream over a text: what is text to it, an atom, a string, a list and []
%    and never a number; its characters, lines and positions, a seek back, and
%    the properties it has and has not (a file name); a stream argument given
%    already is refused;
%  - read_string/3: so many characters, or all of them, their number; the
%    length checked;
%  - read_string/5: to a separator, taken and answered as its code, or to the end,
%    -1; the padding taken off both ends; what each argument may be;
%  - read_term's options: comments(C), those before the term and in it and none
%    that a quoted atom or 0'% holds, the end of the file's too; double_quotes(Q) of
%    this read alone; syntax_errors(H); singletons(V), every named variable that
%    stands once, and singletons(warning), a load's words.
%  Run by BOTH SWI-Prolog and cocolog, output compared byte for byte. Through 4.9.0
%  cocolog had none of the three, and took the options without effect.
:- set_prolog_flag(double_quotes, codes).
:- style_check(-singleton).

%% a term with its variables named and its streams all one name
pv(T) :- \+ \+ ( ps(T, T1), term_variables(T1, Vs), pb(Vs, 0), print(T1) ).
pb([], _).
pb(['$VAR'(N)|Vs], N) :- N1 is N + 1, pb(Vs, N1).
ps(X, X) :- var(X), !.
ps(X, stream) :- is_stream(X), \+ atom(X), !.
ps(X, Y) :- compound(X), !, X =.. [F|As], ps_(As, Bs), Y =.. [F|Bs].
ps(X, X).
ps_([], []).
ps_([A|As], [B|Bs]) :- ps(A, B), ps_(As, Bs).

t(L, G) :- catch(( G -> R = yes(G) ; R = no ), E, R = caught(E)),
    ( R = caught(error(F, C)) -> pv(L-caught(F, C)) ; pv(L-R) ), nl.

main :-
    opens, counted, separated, options, util, said.

opens :-
    t(o1, ( open_string('ab\ncd', S1), get_char(S1, A1), peek_char(S1, B1), read_line_to_string(S1, C1), read_line_to_string(S1, D1), read_line_to_string(S1, E1) )),
    t(o2, open_string(foo(_), _)), t(o3, open_string(_, _)), t(o4, open_string(12, _)), t(o5, open_string(1.5, _)),
    t(o6, ( open_string([], S6), get_char(S6, C6) )), t(o7, open_string([a|b], _)), t(o8, open_string([a|_], _)),
    t(o9, ( open_string([a, b], S9), read_string(S9, _, X9) )), t(o10, ( open_string("cde", S10), read_string(S10, _, X10) )),
    t(o11, open_string([a, 1], _)), t(o12, open_string([_], _)),
    t(o13, ( open_string('', S13), get_char(S13, C13), at_end_of_stream(S13) )),
    t(o14, ( open_string('h\u00e9llo\nx', S14), get_char(S14, _), get_char(S14, C14), character_count(S14, N14), line_position(S14, P14),
             read_line_to_codes(S14, _), line_count(S14, L14) )),
    t(o15, ( open_string(abc, S15), put_char(S15, a) )), t(o16, open_string(abc, foo)), t(o17, open_string(abc, user_input)),
    t(o18, ( open_string('p(X, Y). q(X).', S18), read(S18, T18), read(S18, U18), read(S18, V18) )),
    t(o19, ( open_string(abcdef, S19), get_char(S19, _), stream_property(S19, position(P19)), get_char(S19, C19), get_char(S19, _),
             set_stream_position(S19, P19), get_char(S19, D19), P19 = '$stream_position'(_, _, _, _) )),
    t(o20, ( open_string(abc, S20), stream_property(S20, file_name(_)) )), t(o21, ( open_string(abc, S21), stream_property(S21, mode(M21)) )),
    t(o22, ( open_string(abc, S22), stream_property(S22, input), \+ stream_property(S22, output), stream_property(S22, type(T22)) )),
    t(o23, \+ \+ ( open_string(abc, S23), close(S23), catch(get_char(S23, _), error(existence_error(stream, X23), _), X23 == S23) )),
    t(o24, ( open_string('foo(', S24), read(S24, _) )), t(o25, ( open_string('a. b c. d.', S25), read(S25, _), read(S25, _) )),
    t(o26, ( open_string('x', S26), open_string('y', T26), get_char(S26, A26), get_char(T26, B26), S26 \== T26 )),
    t(o27, clause(open_string(_, _), _)), t(o28, ( open_string("a\nb\n", S28), read_stream_to_codes(S28, C28) )).

counted :-
    t(c1, ( open_string('hello world', S1), read_string(S1, 5, A1), read_string(S1, 100, B1), read_string(S1, 5, C1) )),
    t(c2, ( open_string('hello world', S2), read_string(S2, L2, A2) )), t(c3, ( open_string(hello, S3), read_string(S3, 0, A3) )),
    t(c4, ( open_string(hello, S4), read_string(S4, -1, _) )), t(c5, ( open_string(hello, S5), read_string(S5, a, _) )),
    t(c6, ( open_string(hello, S6), read_string(S6, 2.0, _) )), t(c7, ( open_string(hello, S7), read_string(S7, 1r2, _) )),
    t(c8, read_string(_, 5, _)), t(c9, read_string(nostream, 5, _)), t(c10, read_string(foo(x), 5, _)), t(c11, read_string(user_output, 5, _)),
    t(c12, ( open_string(hello, S12), read_string(S12, 3, hel) )), t(c13, ( open_string(hello, S13), read_string(S13, 3, X13), string(X13), X13 == "hel" )),
    t(c14, ( open_string('h\u00e9\u20ac\U0001F600x', S14), read_string(S14, 3, A14), read_string(S14, N14, B14) )),
    t(c15, ( open_string('', S15), read_string(S15, N15, A15) )).

separated :-
    t(s1, ( open_string('a, b ,c\nd', S1), read_string(S1, ',', ' ', E1, A1), read_string(S1, ',\n', ' ', E2, A2), read_string(S1, ',\n', ' ', E3, A3),
            read_string(S1, ',\n', ' ', E4, A4), read_string(S1, ',\n', ' ', E5, A5) )),
    t(s2, ( open_string("  line one \r\nline two", S2), read_string(S2, "\n", "\r", F1, B1), read_string(S2, "\n", "\r\t ", F2, B2) )),
    t(s3, ( open_string("", S3), read_string(S3, "\n", "\r", F3, B3) )), t(s4, ( open_string("\n", S4), read_string(S4, "\n", "\r", F4, B4), read_string(S4, "\n", "\r", F5, B5) )),
    t(s5, ( open_string("ab", S5), read_string(S5, _, "\r", _, _) )), t(s6, ( open_string("ab", S6), read_string(S6, "a", _, _, _) )),
    t(s7, ( open_string("ab", S7), read_string(S7, foo(a), "", _, _) )), t(s8, ( open_string("ab", S8), read_string(S8, "", 1, _, _) )),
    t(s9, ( open_string('ab\u00e9c\u00e9', S9), read_string(S9, '\u00e9', a, G1, C1), read_string(S9, '', 'c\u00e9', G2, C2) )),
    t(s10, ( open_string("ab", S10), read_string(S10, "", "", x, _) )), t(s11, read_string(_, "", "", _, _)), t(s12, read_string(user_output, "", "", _, _)),
    t(s13, read_string(nos, "", "", _, _)), t(s14, ( open_string("   ", S14), read_string(S14, "", " ", G4, C4) )),
    t(s15, ( open_string("xxaxbxx,", S15), read_string(S15, ",", "x", G5, C5) )), t(s16, ( open_string("a b", S16), read_string(S16, [], [], G6, C6) )).

%% every term of Text read with Options, and what stopped it
rt(L, Text, Os) :- open_string(Text, S), rts(L, 1, S, Os), close(S).
rts(L, N, S, Os) :-
    copy_term(Os, O1),
    (   catch(read_term(S, T, O1), E, true)
    ->  (   nonvar(E) -> ( E = error(F, C) -> pv(L/N-err(F, C)) ; pv(L/N-E) ), nl
        ;   pv(L/N-T-O1), nl, ( T == end_of_file -> true ; N1 is N + 1, rts(L, N1, S, Os) )
        )
    ;   pv(L/N-failed), nl, ( at_end_of_stream(S) -> true ; N1 is N + 1, rts(L, N1, S, Os) )
    ).

options :-
    rt(m1, '% one\n/* two */ a(/* three */ X, % four\n Y). % five\n/* six */ b. /**/ c. % seven\n/*eight*/', [comments(_)]),
    rt(m2, 'a. b', [comments(_)]), rt(m3, 'f(0\'%, \'/*\', "%x"). a%b\n.', [comments(_)]), rt(m4, 'a. b.', [comments(foo)]),
    t(m5, ( open_string('% x\na. b.', S5), read_term(S5, _, [comments([])]) )),
    rt(m6, '  % x\n  a%y\n.', [comments(_), term_position(_), subterm_positions(_)]), rt(m7, '%\u00e9\u20ac\n/*\u00e9*/ a. ', [comments(_)]),
    rt(q1, 'a("x"). "y".', [double_quotes(atom)]), rt(q2, 'a("x"). "y".', [double_quotes(string)]), rt(q3, 'a("x").', [double_quotes(chars)]),
    rt(q4, 'a("x").', [double_quotes(codes)]), rt(q5, 'a("x").', [double_quotes(foo)]), rt(q6, 'a("x").', [double_quotes(_)]), rt(q7, 'a("x").', [double_quotes(1)]),
    rt(q8, 'a("x").', []), rt(q9, 'a("x" b).', [double_quotes(atom)]), rt(q10, 'a("x").', []),
    rt(h1, 'a. b c. d.', [syntax_errors(error)]), rt(h2, 'a. b c. d.', [syntax_errors(quiet)]),
    t(h3, rt(h3, 'a. b c. d.', [syntax_errors(_)])), t(h4, rt(h4, 'a. b c. d.', [syntax_errors(1)])),
    rt(v1, 'a(__a,_b,_B,_,_1,X,Yy,_).', [singletons(_)]), rt(v2, 'a(__a,_b,_B,_,_1,X,__a,_b,_B,_,_1,X).', [singletons(_)]), rt(v3, 'a(X,X,Y),b(_A,_A).', [singletons(_)]),
    rt(v4, 'a(X, Y, _Z, X).', [singletons(foo)]),
    rt(x1, 'a. b.', [module(user)]), rt(x2, 'a(X). ', [variable_names(_), variables(_), singletons(_), syntax_errors(quiet), double_quotes(atom), comments(_)]).

%% the rest of library(readutil), over a text and a file
util :-
    open_string('ab\ncd', S), findall(C-T, ( member(_, [1, 2, 3]), read_line_to_codes(S, C, T) ), L1), pv(u1-L1), nl,
    t(u2, ( open_string('ab\ncd', S2), read_stream_to_codes(S2, C2, T2), T2 = [x] )), t(u3, ( open_string('', S3), read_line_to_codes(S3, C3, T3) )),
    open('util.txt', write, O), format(O, 'a(X, Y).~n"s". b c.~n', []), close(O),
    t(u4, read_file_to_string('util.txt', S4, [])), t(u5, ( read_file_to_codes('util.txt', C5, [tail(T5)]), T5 = [x] )),
    t(u6, read_file_to_terms('util.txt', _, [])), t(u7, read_file_to_terms('nofile.txt', _, [])), t(u8, read_file_to_string('util.txt', _, foo)),
    open('util.txt', write, O2), format(O2, 'a(X, Y).~n"s". b(c).~n', []), close(O2),
    t(u9, read_file_to_terms('util.txt', T9, [])), t(v1, read_file_to_terms('util.txt', V1, [tail(W1), double_quotes(atom)])), t(v2, read_file_to_codes('util.txt', _, [encoding(foo)])).

%% what a read says, on user_error: a file's place in it
said :-
    flush_output,
    open('said.txt', write, O), format(O, 'a(X).~nb(Y, Y).~n~nc(Z,~n W).~n  d e.~n f.~n', []), close(O),
    open('said.txt', read, I),
    forall(member(_, [1, 2, 3]), ( read_term(I, T, [singletons(warning)]), flush_output, pv(T), nl, flush_output )),
    ( read_term(I, T2, [syntax_errors(dec10)]) -> pv(T2), nl ; writeln(no) ), flush_output, close(I),
    open('said.txt', write, O2), format(O2, 'd e.~n', []), close(O2),
    open('said.txt', read, I2), ( read_term(I2, T3, [syntax_errors(fail)]) -> pv(T3), nl ; writeln(no) ), flush_output, close(I2),
    open_string('a(__a,_b,_B,_,_1,X,Yy,_).', S), read_term(S, _, [singletons(warning)]), close(S).

%  What a module's file says of an operator that stands is that file's alone (cocolog 5.2.0),
%  and the operators its module/2 exports are whoever's loads it. Two files are written, read
%  and read again, and rules with `=>' read after them, by both systems, output compared byte
%  for byte. A NEW operator that a module's file declares and does not export is everybody's in
%  cocolog and the module's in swipl (COMPAT.md): none here.
:- dynamic home/1.

lines(one, [ ':- module(mop_one, [r1/1, r2/1, op(700, xfx, ===>), op(200, xfy, ^^)]).',
             ':- op(800, xfx, =>).', ':- op(700, xfx, -->).', ':- op(0, xfx, =@=).', ':- op(200, xfy, [mod, rem]).', ':- op(900, fy, -).',
             'rule(a => b, c).', 'rule((d => e), (f --> g)).', 'rule(- a = b, x).', 'rule(a mod b * c, y).',
             'r1(L) :- findall(X-Y, rule(X, Y), L).', 'r2(T) :- T = (p ===> q ^^ r ^^ s).',
             ':- initialization(( current_op(P, xfx, =>), write(at_the_end(P)), nl )).' ]).
lines(two, [ ':- module(mop_two, [t/2, u/1]).', 't(X, Y), X > 0 => Y = pos.', 't(X, Y), X < 0 => Y = neg, true.', 't(_, Y) => Y = zero.',
             'u((a => b, c)).', 'u((a --> b, c)).', 'u(- a = b).', 'u(a mod b * c).', 'u(x =@= y).' ]).

put(N) :- home(D), atomic_list_concat([D, '/', N, '.pl'], P), lines(N, Ls), open(P, write, S), forall(member(L, Ls), ( write(S, L), nl(S) )), close(S).
w(G) :- ( catch(G, E, ( E = error(F, _), print(F), nl, fail )) -> true ; write(no), nl ).
show(T) :- write_canonical(T), nl.

main :-
    tmp_file(mop, D), make_directory(D), assertz(home(D)), put(one), put(two), working_directory(Was, D),
    w(( use_module(one), r1(L1), show(L1), r2(T1), show(T1) )),
    ops,
    w(( use_module(two), t(1, A), t(-1, B), t(0, C), show([A, B, C]), forall(u(X), show(X)) )),
    %% read again, with the other's text in between
    w(( put(one), load_files(one, [if(true)]), r1(L2), show(L2) )), ops,
    w(( put(two), load_files(two, [if(true)]), t(-1, B2), show(B2), findall(X, u(X), L3), length(L3, N3), show(N3) )),
    %% what module/2 said, asked for
    w(( module_property(mop_one, exports(E1)), msort(E1, S1), show(S1) )), w(( module_property(mop_one, exported_operators(O1)), msort(O1, S2), show(S2) )),
    w(( module_property(mop_two, exported_operators(O2)), show(O2) )), w(module_property(mop_three, _)), w(( module_property(user, class(C3)), show(C3) )), w(( module_property(mop_two, class(C4)), show(C4) )),
    w(( module_property(mop_one, file(F1)), file_base_name(F1, B1), show(B1) )), w(module_property(1, class(_))),
    w(( term_to_atom(T4, 'a => b, c'), show(T4) )), w(( term_to_atom(T5, 'x ===> y ^^ z'), show(T5) )), w(( T6 = (a => b), print((T6, c)), nl )),
    working_directory(_, Was), forall(member(N, [one, two]), ( atomic_list_concat([D, '/', N, '.pl'], P), delete_file(P) )), delete_directory(D).
ops :- forall(member(O, [=>, -->, =@=, mod, rem, -, ===>, ^^]), ( findall(P-T, current_op(P, T, O), L0), msort(L0, L), show(O-L) )).

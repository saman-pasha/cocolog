%  library(clpfd), swipl's own file (lib/swipl/clpfd.pl), over cocolog's attributed variables
%  (5.2.0): the constraints, what they leave as goals, reification, labelling, the global
%  constraints, the errors, and puzzles. Run by BOTH SWI-Prolog and cocolog, output compared
%  byte for byte. Every number here stays inside 64 bits: past them cocolog raises where swipl
%  has bignums (COMPAT.md).
:- use_module(library(clpfd)).

p(T) :- \+ \+ ( copy_term_nat(T, C), numbervars(C, 0, _), print(C) ).
%% the goal, its first answer and what is left waiting
t(G) :- catch(( G -> term_attvars(G, Vs), ( Vs == [] -> p(G) ; copy_term(G, G1, Gs0), residue(Gs0, Gs), p(G1), write(' <- '), p(Gs) ) ; write(no) ), E, ( E = error(F, _) -> p(F) ; p(E) )), nl.
residue([], []).
residue([_:G|Gs], [G|Hs]) :- !, residue(Gs, Hs).
residue([G|Gs], [G|Hs]) :- residue(Gs, Hs).
%% all of them
a(G) :- catch(( findall(G, G, L), length(L, N), p(N-L) ), E, ( E = error(F, _) -> p(F) ; p(E) )), nl.
d(Xs) :- ( var(Xs) ; integer(Xs) ), !, fd_dom(Xs, D), p(D), nl.
d(Xs) :- maplist(d, Xs).

main :-
    %% domains
    t(( X1 in 1..5, X1 #> 2 )), t(( X2 in 1..5, X2 #\= 3 )), t(( X3 in 1..3 \/ 5..9 \/ 12, X3 #> 2, X3 #< 9 )), t(X4 in inf..3), t(X4 #>= 3), t(( X5 in 1..3, X5 in 3..7 )), t(( X6 in 1..3, X6 in 5..7 )),
    t([_, _] ins 0..1), t(( X7 in 1..9, fd_inf(X7, _), fd_sup(X7, _), fd_size(X7, _), fd_dom(X7, _), fd_degree(X7, _) )), t(( X8 #> 3, fd_var(X8), fd_size(X8, _) )), t(fd_var(3)),
    t(( X9 in 1..5, fd_set(X9, S9), fdset_to_list(S9, _) )), t(( list_to_fdset([1, 2, 5], S10), _ in_set S10 )), t(( empty_fdset(S11), _ in_set S11 )),
    %% arithmetic, one way and the others
    t(_ #= 3+4*2), t(3 #= _+1), t(X12*X12 #= 49), t(( X13*X13 #= 49, X13 #> 0 )), t(( X14 #= 2^10, X14 #= _^2 )), t(10 #= _*3), t(_ #= abs(-3)), t(4 #= abs(_)), t(_ #= max(3, 7)-min(3, 7)), t(_ #= 17//5), t(_ #= -17//5), t(_ #= -17 div 5), t(_ #= -17 mod 5), t(_ #= -17 rem 5),
    t(( _ #= Y15*3, Y15 in 1..4 )), t(( X16+Y16 #= 5, X16-Y16 #= 1 )), t(( _ #= Y17, Y17 #= 3 )), t(( X18 #= Y18+1, Y18 #= X18+1 )), t(( X19 #< Y19, Y19 #< X19 )), t(( [X20, Y20] ins 0..9, X20+Y20 #= 17, X20 #< Y20 )), t(_ #= 1//0), t(_ #= msb(100)), t(_ #= 6 xor 3), t(_ #= 6 /\ 3), t(_ #= 6 \/ 3), t(_ #= 1 << 5), t(_ #= gcd(12, 18)),
    t(( X21 in 0..10, X21 mod 3 #= 2, X21 #> 5 )), t(( _ #= 3*Y22+2*Z22, [Y22, Z22] ins 0..2 )), t(2*_+4 #= 10), t(( 7 #= X24*Y24, X24 #> 1, Y24 #> 0 )),
    %% bound outside
    t(( X25 #> 3, X25 = 2 )), t(( X26 #> 3, X26 = 5 )), t(( X27 #> 3, X27 = a )), t(( X28 #> 3, Y28 #< 6, X28 = Y28 )), t(( X29 in 0..3, memberchk(X29, [5, 4, 2, 1]) )), t(( X30 in 0..3, \+ X30 = 4 )),
    %% reified
    t(( B1 #<==> (X31 #> 3), X31 in 0..5, B1 = 1 )), t(( _ #<==> (X32 #> 3), X32 #= 7 )), t(( _ #<==> (X33 #> 3), X33 in 0..9 )), t(( X34 #> 3 #\/ X34 #< 1, X34 in 0..3 )), t(( X35 #= 1 #==> _ #= 2, X35 = 1 )), t(( #\ X36 #= 1, X36 in 1..2 )), t(( X37 #> 1 #/\ X37 #< 5 )), t(( X38 in 0..1, Y38 in 0..1, X38 #\ Y38 #<==> 1, X38 = 1 )), t(( X39 in 1..4 #<==> B39, X39 = 9, B39 == 0 )),
    t(( length(L40, 4), L40 ins 0..1, sum(L40, #=, 1), L40 = [0, 0|_] )), t(( _ #= 5 // Y41 #<==> B41, Y41 = 0, B41 == 0 )),
    %% labelling
    a(( X50 in 1..3, indomain(X50) )), a(( [X51, Y51] ins 1..3, X51 #< Y51, label([X51, Y51]) )), a(( [X52, Y52] ins 0..2, X52+Y52 #= 2, labeling([max(X52)], [X52, Y52]) )), a(( [X53, Y53] ins 0..3, labeling([min(X53*Y53-X53), down], [X53, Y53]) )),
    a(( X54 in 1..5, labeling([bisect], [X54]) )), a(( X55 in 1..5, labeling([enum, down], [X55]) )), t(label([_])), t(labeling([nope], [_])), t(( X56 #> 0, label([X56]) )), a(( [X57, Y57] ins 1..3, X57 #\= Y57, labeling([ffc], [X57, Y57]) )),
    %% several at once
    a(( length(L60, 3), L60 ins 1..3, all_different(L60), label(L60) )), t(( [X61, Y61, Z61] ins 1..2, all_distinct([X61, Y61, Z61]) )), t(( X62 in 1..2, Y62 in 1..2, Z62 in 1..3, all_distinct([X62, Y62, Z62]) )), a(( L63 = [_, _, _], L63 ins 0..2, sum(L63, #=<, 1), label(L63) )),
    a(( scalar_product([2, 3], [X64, Y64], #=, 12), [X64, Y64] ins 0..9, label([X64, Y64]) )), a(( element(I65, [3, 1, 4, 1, 5], 1), label([I65]) )), a(( tuples_in([[X66, Y66]], [[1, 2], [1, 3], [2, 4]]), Y66 #> 2, label([X66, Y66]) )), t(( lex_chain([[1, X67], [1, 2]]), X67 #> 1 )),
    a(( global_cardinality([X68, Y68, Z68], [1-2, 5-1]), label([X68, Y68, Z68]) )), a(( length(L69, 4), circuit(L69), label(L69) )), a(( automaton([X70, Y70, Z70], [source(a), sink(b)], [arc(a, 0, a), arc(a, 1, b), arc(b, 0, b)]), label([X70, Y70, Z70]) )),
    a(( tasks(3, Ts71, [S71, T71, U71]), [S71, T71, U71] ins 0..3, cumulative(Ts71, [limit(1)]), T71 #> S71, label([S71, T71, U71]) )), t(transpose([[1, 2, 3], [4, 5, 6]], _)), t(( chain([X72, Y72, Z72], #<), [X72, Y72, Z72] ins 1..4 )), t(( disjoint2([r(X73, 2, 0, 2), r(1, 2, 1, 2)]), X73 in 0..3 )), t(zcompare(_, 1, 2)), t(( zcompare(<, X74, 3), X74 #> 0 )),
    %% errors
    t(X80 in foo), t(a #= _), t(_ #= foo(1)), t(_ in 1), t(( X80 #> a )), t(_ ins 0..1), t(sum([_], foo, 1)), t(1.5 #= _),
    %% puzzles
    send(P90), p(P90), nl, queens(8, Q91), p(Q91), nl, findall(Q, queens(6, Q), Qs92), p(Qs92), nl, findall(Q, queens(8, Q), Qs93), length(Qs93, N93), p(N93), nl, queens(16, Q94), p(Q94), nl,
    sudoku(S95), maplist(labeling([ff]), S95), forall(member(R, S95), ( p(R), nl )), magic(M96), p(M96), nl, knapsack(K97), p(K97), nl.

tasks(_, [task(S, 2, _, 1, a), task(T, 1, _, 1, b), task(U, 1, _, 1, c)], [S, T, U]).

send([S,E,N,D] + [M,O,R,E] = [M,O,N,E,Y]) :-
    Vars = [S,E,N,D,M,O,R,Y], Vars ins 0..9, all_different(Vars),
    S*1000 + E*100 + N*10 + D + M*1000 + O*100 + R*10 + E #= M*10000 + O*1000 + N*100 + E*10 + Y,
    M #\= 0, S #\= 0, p(Vars), nl, d(Vars), label(Vars).

queens(N, Qs) :- length(Qs, N), Qs ins 1..N, safe(Qs), labeling([ff], Qs).
safe([]).
safe([Q|Qs]) :- no_attack(Q, Qs, 1), safe(Qs).
no_attack(_, [], _).
no_attack(Q, [Q1|Qs], D) :- Q #\= Q1, abs(Q-Q1) #\= D, D1 is D+1, no_attack(Q, Qs, D1).

sudoku(Rows) :-
    Rows = [[_,_,_,_,_,_,_,_,_],[_,_,_,_,_,3,_,8,5],[_,_,1,_,2,_,_,_,_],[_,_,_,5,_,7,_,_,_],[_,_,4,_,_,_,1,_,_],[_,9,_,_,_,_,_,_,_],[5,_,_,_,_,_,_,7,3],[_,_,2,_,1,_,_,_,_],[_,_,_,_,4,_,_,_,9]],
    Rows = [[9,8,7|_]|_], append(Rows, Vs), Vs ins 1..9, maplist(all_distinct, Rows), transpose(Rows, Cols), maplist(all_distinct, Cols),
    Rows = [As, Bs, Cs, Ds, Es, Fs, Gs, Hs, Is], blocks(As, Bs, Cs), blocks(Ds, Es, Fs), blocks(Gs, Hs, Is).
blocks([], [], []).
blocks([A, B, C|As], [D, E, F|Bs], [G, H, I|Cs]) :- all_distinct([A, B, C, D, E, F, G, H, I]), blocks(As, Bs, Cs).

magic(Sq) :- Sq = [A, B, C, D, E, F, G, H, I], Sq ins 1..9, all_different(Sq), maplist(line, [[A, B, C], [D, E, F], [G, H, I], [A, D, G], [B, E, H], [C, F, I], [A, E, I], [C, E, G]]), A #< C, A #< G, C #< G, label(Sq).
line(L) :- sum(L, #=, 15).

knapsack(Vs-V) :- Vs = [A, B, C, D], Vs ins 0..5, 3*A + 4*B + 7*C + 8*D #=< 25, V #= 4*A + 5*B + 10*C + 11*D, once(labeling([max(V)], Vs)).

%  A file that asks whether a predicate is defined before it defines it, read
%  again and again, as swipl 9.0.4 reads it (cocolog 4.5.0).
%  Run by BOTH SWI-Prolog and cocolog, output compared byte for byte.
%
%  `:- if(\+ current_predicate(helper/1)). helper(mine). :- endif.' keeps the
%  helper at every read: what the file said last time is not there while it is
%  read again. Through 4.4.0 the second read found its own old clause, left the
%  helper out and took it away at its end, and the third put it back. A clause
%  of another file's counts, and what the read has come to counts from there.
%  A dynamic or a multifile declaration of the old text stands, as swipl's.

mk(F, Ls) :- open(F, write, S), forall(member(L, Ls), ( write(S, L), nl(S) )), close(S).
all(G, X, L) :- findall(X, catch(G, _, fail), L).
twice(F, G, X) :- forall(member(_, [1, 2, 3, 4]), ( consult(F), all(G, X, L), print(L), nl )).
asked(P) :- ( current_predicate(P) -> write(yes) ; write(no) ), write(' ').
defined(H) :- ( predicate_property(H, defined) -> write(yes) ; write(no) ), write(' ').

:- dynamic said/1.

main :-
    mk('rg_a.pl', [ ':- if(\\+ current_predicate(rg_a/1)).', 'rg_a(mine).', ':- endif.', 'rg_p(1).' ]),
    twice(rg_a, rg_a(X1), X1),
    mk('rg_b.pl', [ ':- if(\\+ predicate_property(rg_b(_), defined)).', 'rg_b(mine).', 'rg_b(two).', ':- endif.' ]),
    twice(rg_b, rg_b(X2), X2),
    mk('rg_c.pl', [ ':- asked(rg_c/1), defined(rg_c(_)).', 'rg_c(1).', ':- asked(rg_c/1), defined(rg_c(_)).',
                    'rg_c(2).', ':- asked(rg_c/1), asked(rg_d/2), nl.', 'rg_d(1, 1).' ]),
    twice(rg_c, rg_c(X3), X3),
    mk('rg_e.pl', [ ':- if(\\+ current_predicate(rg_e/1)).', ':- discontiguous(rg_e/1).', 'rg_e(mine).', ':- endif.' ]),
    twice(rg_e, rg_e(X4), X4),
    mk('rg_f.pl', [ ':- if(\\+ current_predicate(rg_f/1)).', ':- dynamic(rg_f/1).', 'rg_f(mine).', ':- endif.', 'rg_g(1).' ]),
    twice(rg_f, rg_f(X5), X5),
    %% another file's clause counts: the second file leaves the helper to the first
    mk('rg_h.pl', [ ':- if(\\+ current_predicate(rg_h/1)).', 'rg_h(first).', ':- endif.' ]),
    mk('rg_i.pl', [ ':- if(\\+ current_predicate(rg_h/1)).', 'rg_h(second).', ':- endif.', 'rg_i(1).' ]),
    consult(rg_h), consult(rg_i), consult(rg_i), all(rg_h(X6), X6, L6), print(L6), nl,
    ( current_predicate(rg_a/1) -> print(there) ; print(gone) ), nl,
    findall(N/A, ( member(N/A, [rg_a/_, rg_c/_, rg_d/_, rg_nope/_]), current_predicate(N/A) ), L7), print(L7), nl.

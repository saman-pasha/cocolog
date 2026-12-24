%  A LIBRARY'S OWN PREDICATES WHERE THE PROGRAM HAS THEIR NAMES (5.3.1), by swipl and by cocolog: a goal library(when) keeps in an
%  attribute and calls by call/1, the same in what copy_term/3 shows, library(clpfd)'s
%  initialization/1 goal and the directives of a library read after the program; and a
%  library's export the program imported, which no assert changes.
trigger_determined(a, b, c).
trigger(alarm, on).
check_disj(1, 2, 3).
lex_le(1, 2).
warn_if_bounded_arithmetic :- write(program_called), nl.
:- use_module(library(clpfd)).

s(T) :- \+ \+ ( numbervars(T, 0, _), print(T) ), nl.

main :-
    X in 1..3, X #> 2, print(X), nl,
    when(?=(A, B), ( write(hello), nl )), A = 1, write(one), nl, B = 2, write(two), nl,
    when((nonvar(C), nonvar(D)), true), copy_term(C-D, C1, G1), s(C1-G1),
    when(( nonvar(E) ; nonvar(F) ), true), copy_term(E-F, E1, G2), s(E1-G2),
    when(?=(G, H), true), copy_term(G-H, H1, G3), s(H1-G3),
    when(( ground(I), nonvar(J) ; ?=(J, K) ), true), copy_term(f(I, J, K), I1, G4), s(I1-G4),
    lex_chain([[L], [M]]), copy_term(L-M, L1, G5), s(L1-G5),
    catch(assertz(label(x)), Er, true), s(Er), catch(retract(label(_)), Er2, true), s(Er2),
    catch(retractall(sum(_, _, _)), Er3, true), s(Er3),
    N in 1..3, findall(N, label([N]), Ns), print(Ns), nl.

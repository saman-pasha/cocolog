%  AN ENUMERATION WHOSE LAST ANSWER A HOOK REFUSES ENDS (5.3.1), by swipl and by cocolog: between/3
%  under dif/2, freeze/2 and a domain, labeling/2's enum, sub_atom/5 and string_code/3, which walk
%  the same way. Through 5.3.0 between/3 counted below its last value for ever.
:- set_prolog_flag(double_quotes, atom).
:- use_module(library(clpfd)).
t(G) :- ( catch(G, E, (print(E), nl)) -> \+ \+ ( copy_term(G, G2, _), numbervars(G2, 0, _), print(G2) ) ; print(no) ), nl.
main :- t((dif(X, 3), findall(X, between(1, 3, X), _))), t((freeze(Y, fail), between(1,1,Y))), t((Z #> 5, between(1,3,Z))), t(([A,B,C] ins 1..2, all_different([A,B,C]), labeling([enum], [A,B,C]))), t((K in 1..3, findall(K, between(1, 5, K), _))), t((dif(P,2), sub_atom(abc, P, 1, _, _))), t(( dif(Q,3), string_code(Q, "abc", _))), t(findall(W, between(1,3,W), _)), t(findall(W, (between(1,inf,W), (W > 4 -> ! ; true)), _)).

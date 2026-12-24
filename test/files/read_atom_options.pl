%  READ_TERM/2'S singletons(_), comments(C) AND syntax_errors(H) IN READ_TERM_FROM_ATOM/3 AND
%  TERM_STRING/3 (5.3.1), and of a stream's read beside cycles(true), whose term is a cycle: a walk of
%  it for the singletons never ended through 5.3.0. By swipl and by cocolog.
p(T) :- \+ \+ ( numbervars(T, 0, _), print(T) ).

t(A, O) :- open_string(A, S), ( catch(read_term(S, T, O), E, (p(E), nl)) -> \+ \+ ( numbervars(T-O, 0, _), p(T-O) ) ; print(no) ), nl, close(S).
main :- t('f(_,X). ', [singletons(_)]), t('f(_,_,X,_Y,Z,Z). ', [singletons(_)]), t('@(X, [X = f(X,Y)]). ', [cycles(true),variables(_)]), t('@(X, [X = f(X,Y)]). ', [cycles(true),singletons(_)]), t('@(X, [X = f(X)]). ', [cycles(true),singletons(_), variable_names(_)]), t('@(X, [X = f(X, Y)]). ', [cycles(true),singletons(warning)]),
 catch((read_term_from_atom('f(X, X, Y,_)', T, [singletons(La)]), p(T-La), nl), E, (p(E), nl)),
 catch((read_term_from_atom('f(X, X, Y,_)', T1, [singletons(warning)]), p(T1), nl), E1, (p(E1), nl)),
 catch((read_term_from_atom('f(X,Y) % c', T2, [comments(C)]), p(T2-C), nl), E2, (p(E2), nl)),
 catch((read_term_from_atom('/* a */ f(X,Y) /* b */ . % c', T3, [comments(C3)]), p(T3-C3), nl), E3, (p(E3), nl)),
 forall(member(M, [fail, dec10, quiet, error, foo]), ( catch(( read_term_from_atom('f(X Y', T4, [syntax_errors(M)]) -> p(yes(T4)) ; print(no) ), E4, p(raised(E4))), nl)),
 forall(member(M, [fail, dec10, quiet, error, foo]), ( catch(( term_string(T4, 'f(X Y', [syntax_errors(M)]) -> p(yes(T4)) ; print(no) ), E4, p(raised(E4))), nl)),
 catch((term_string(T5, 'f(X, X, Y) % d', [singletons(L5), comments(C5), variables(V5), variable_names(N5)]), p(T5-L5-C5-V5-N5), nl), E5, (p(E5), nl)),
 catch((read_term_from_atom('@(X, [X = f(X,Y)])', T6, [cycles(true), singletons(L6), variables(V6)]), p(T6-L6-V6), nl), E6, (p(E6), nl)).

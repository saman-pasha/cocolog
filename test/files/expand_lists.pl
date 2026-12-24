%  WHAT TERM_EXPANSION/2 GIVES THAT BEGINS A LIST AND IS NONE (5.3.1), by swipl and by cocolog: the whole answer refused, a list
%  in it too, with the load's type error at the term; through 5.3.0 its pairs were clauses of '[|]'/2.
main :- consult(xl), t(b1), t(b2), t(c2), t(b3), t(b4), t(c4), t(b5), t(c5), t(d5), t(b6).
t(X) :- ( catch(X, _, fail) -> write(yes(X)) ; write(no(X)) ), nl.

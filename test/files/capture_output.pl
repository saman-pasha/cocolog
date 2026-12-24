%  WHAT A CAPTURE CATCHES AND WHAT IT LEAVES (5.3.1), by swipl and by cocolog: with_output_to/2, `~@'
%  and a portray goal while set_output/1 has a file, put_char/1, nl/1 and write_term/3 among what is
%  caught; a goal that calls set_output/1 itself, whose stream is closed after; the current output
%  put back at the end, an error's too; line_position/2, line_count/2 and character_count/2 inside
%  one and of a file the engine writes to; an alias given to the current output. Through 5.3.0 the
%  first were written to the file, and the second left the console closed.
f(F) :- open(F, read, S), rd(S, L), close(S), atom_codes(A, L), print(F-A), nl.
rd(S, L) :- get_code(S, C), ( C == -1 -> L = [] ; L = [C|T], rd(S, T) ).
p(T) :- \+ \+ ( numbervars(T, 0, _), print(T) ).
t(G) :- ( catch(G, E, (print(E), nl)) -> true ; print(no), nl ), flush_output(user_output), true.
portray(zz) :- put_char(p), write(q), nl(current_output), write(r).
main :- forall(clause(w(N), B), ( write(N), nl, t(B) )).
w(1) :- open('o1.txt', write, S), set_output(S), with_output_to(atom(A), (put_char(w), nl, write(x))), set_output(user_output), close(S), print(A), nl, f('o1.txt').
w(2) :- open('o2.txt', write, S), set_output(S), with_output_to(atom(A), (put_char(current_output, w), nl(current_output))), with_output_to(atom(B), write_term(current_output, q, [])), format('a~@b', [put_char(current_output, x)]), set_output(user_output), close(S), print(A-B), nl, f('o2.txt').
w(3) :- open('o3.txt', write, S), with_output_to(atom(A), (write(one), set_output(S), write(two))), current_output(Y), ( Y == S -> print(still) ; print(back) ), nl, close(S), write(closed), nl, print(A), nl, f('o3.txt').
w(4) :- with_output_to(atom(_), (write(ab), line_position(current_output, L), line_count(current_output, LC), character_count(current_output, CC))), print(L-LC-CC), nl.
w(5) :- open('o5.txt', write, S), set_output(S), write(current_output, ab), line_position(current_output, L), nl, write(abc), put_char(d), line_position(S, L2), line_count(S, L3), character_count(S, L4), format("~t~w~20|~w~n", [x, y]), line_position(S, L5), write(user_output, u), line_position(S, L6), set_output(user_output), close(S), nl, print([L, L2, L3, L4, L5, L6]), nl, f('o5.txt').
w(6) :- open('o6.txt', write, S), set_output(S), with_output_to(atom(A), (current_output(O), open('o7.txt', write, S2), set_output(S2), write(two), set_output(O), close(S2), write(back))), write(more), set_output(user_output), close(S), print(A), nl, f('o6.txt'), f('o7.txt').
w(8) :- write(abc), line_position(user_output, P), nl, print(P), nl.
w(9) :- open('o9.txt', write, S), set_output(S), write(abc), with_output_to(atom(_), (write(xy), nl, write(z))), line_position(S, P), write(d), line_position(S, P2), line_count(S, LC), set_output(user_output), close(S), print(P-P2-LC), nl, f('o9.txt').
w(10) :- set_stream(current_output, alias(foo)), write(foo, hi), nl(foo).
w(11) :- with_output_to(atom(A), ( write(a), with_output_to(atom(B), write(bcd)), line_position(current_output, P), write(e), line_position(current_output, P2) )), print(A-B-P-P2), nl.
w(12) :- open('o12.txt', write, S), set_output(S), write_term(a, []), write_term('*', [partial(true)]), write(S, b), write_term(c, [partial(true)]), set_output(user_output), close(S), f('o12.txt').
w(13) :- open('o13.txt', write, S), catch(with_output_to(atom(_), ( set_output(S), write(x), throw(oops) )), E, true), print(E), nl, close(S), f('o13.txt').
w(14) :- open_string('@(X, [X = f(X)]). ', S), read_term(S, _, [cycles(true), singletons(L)]), print(L), nl.
w(15) :- open_string('@(X, [X = f(X, Y)]). ', S), read_term(S, _, [cycles(true), singletons(L), variables(V)]), p(L-V), nl.
w(16) :- open('o16.txt', write, S), set_output(S), print(f(zz, a)), set_output(user_output), close(S), f('o16.txt').
w(17) :- print(f(zz)), nl.

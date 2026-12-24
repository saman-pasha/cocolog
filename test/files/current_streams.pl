%% current_output and current_input as names of the streams that are current (5.3.0), by swipl and
%% by cocolog: in every predicate that takes a stream, under a set_output/1 and a set_input/1, inside
%% with_output_to/2 and `~@', as an alias a program may not take. And open_string/2 of a text
%% with nothing in it, and blob/2.
:- set_prolog_flag(double_quotes, string).

t(G) :- catch(( G -> W = yes ; W = no ), error(E, C), true), ( var(E) -> \+ \+ ( numbervars(G, 0, _), shown(G, S), p(W-S) ) ; ( nonvar(C), C = context(P, _) -> true ; P = none ), shown(E, E1), p([E1, P]) ).
p(T) :- print(T), nl.

shown(X, Y) :-
    (   var(X) -> Y = X
    ;   blob(X, T), T \== text, T \== reserved_symbol -> Y = stream
    ;   compound(X), X = '$stream'(N), integer(N) -> Y = stream
    ;   compound(X), compound_name_arity(X, _, N), N > 0
    ->  compound_name_arguments(X, F, As), maplist(shown, As, Bs), compound_name_arguments(Y, F, Bs)
    ;   Y = X
    ).

writers :-
    t(write(current_output, x)), t(print(current_output, 'X y')), t(writeq(current_output, 'X')), t(nl(current_output)), t(tab(current_output, 2)),
    t(write_term(current_output, 'A b', [quoted(true)])), t(write_canonical(current_output, 'A')), t(writeln(current_output, a)), t(format(current_output, 'a~w~n', [b])),
    t(put_char(current_output, a)), t(put_byte(current_output, 1)), t(flush_output(current_output)), t(portray_clause(current_output, a(_))),
    t(format(current_output, '~t~w~10||~n', [right])), t(( write(abc), format(current_output, '~t~w~10||~n', [right]) )),
    t(write(current_input, x)), t(format(current_input, x, [])), t(get_char(current_output, _)).

asked :-
    t(is_stream(current_output)), t(is_stream(current_input)), t(is_stream(nosuch)), t(stream_property(current_output, mode(_))), t(stream_property(current_output, alias(_))),
    t(stream_property(current_input, mode(_))), t(stream_property(current_input, alias(_))), t(current_output(current_output)), t(current_input(current_input)),
    t(set_output(current_output)), t(set_input(current_input)), t(set_stream(current_output, encoding(utf8))), t(line_position(current_output, _)),
    t(( write(abc), line_position(current_output, N), nl, N == 3 )).

readers :-
    open_string('hello(world). abc', S), current_input(Old), set_input(S),
    t(peek_char(current_input, _)), t(read(current_input, _)), t(get_char(current_input, _)), t(peek_code(current_input, _)), t(get_code(current_input, _)),
    t(at_end_of_stream(current_input)), t(read_term(current_input, _, [])), t(stream_property(current_input, end_of_stream(_))),
    set_input(Old), close(S).

captured :-
    t(with_output_to(atom(_), write(current_output, x))), t(with_output_to(atom(_), format(current_output, 'x~w', [y]))), t(with_output_to(atom(_), ( put_char(current_output, a), nl(current_output), print(current_output, 'B') ))),
    t(format('~w~@~w~n', [a, write(current_output, b), c])), t(format(atom(_), '~w~@', [a, write(current_output, b)])).

file :-
    tmp_file(cur, F), open(F, write, S), current_output(Old), set_output(S),
    write(current_output, abc), format(current_output, '~w', [def]), put_char(current_output, g), write(h), print(current_output, i), write(' . '), write(user_output, terminal), nl(user_output),
    set_output(Old), close(S),
    open(F, read, R), read_term(R, T, []), close(R), p(T),
    t(open(F, write, _, [alias(current_output)])), t(open(F, read, _, [alias(current_input)])), delete_file(F).

empty :-
    t(( open_string('', S), get_code(S, C), C == -1, get_code(S, D), D == -1 )), t(( open_string([], S1), peek_code(S1, C1), C1 == -1, get_code(S1, D1), D1 == -1 )),
    t(( open_string("", S2), read_term(S2, T, []), T == end_of_file )).

blobs :- forall(member(X, [foo, [], '[]', 1, 1.5, "s", f(x), {}, '', _]), t(blob(X, _))), t(blob(foo, text)), t(blob(foo, 1)), current_output(S), t(blob(S, stream)), recordz(b, c, R), ( blob(R, T) -> p(T) ; p(no) ).

main :- writers, asked, readers, captured, file, empty, blobs.

%% read_term/2's options that say how a text is read, and the back_quotes flag (5.3.0), by swipl
%% and by cocolog: back_quotes(B) and double_quotes(Q), cycles(B), dotlists(B), variables(Vs) and
%% syntax_errors(quiet), of read_term/2 on a stream and of read_term_from_atom/3 and
%% term_string/3; the flag as a goal, as a directive (each file has its own), and what a back quote
%% is under symbol_char. Not here, because cocolog's list cell is '.'/2: what dotlists(false) reads
%% `'.'(a, [])' as (COMPAT.md).
:- set_prolog_flag(double_quotes, codes).

t(G) :-
    catch(( G -> W = yes ; W = no ), error(E, C), true),
    (   var(E) -> p(W-G)
    ;   ( nonvar(C), C = context(P, M) -> true ; nonvar(C), C = string(S, M) -> string_codes(S, Cs), atom_codes(P, Cs) ; P = none, M = none ),
        p([E, P, M])
    ).

p(T) :- ( cyclic_term(T) -> write(cyclic) ; \+ \+ ( numbervars(T, 0, _), print(T) ) ), nl.

%% of a text by read_term_from_atom/3, and on a stream
r(A, O) :-
    t(read_term_from_atom(A, _, O)),
    atom_concat(A, ' . ', A1),
    open_string(A1, S),
    catch(( read_term(S, X, O) -> p(X-O) ; p(no) ), error(E, C), ( ( nonvar(C), C = context(P, M) -> true ; P = none, M = none ), p([E, P, M]) )),
    close(S).

flag :-
    t(current_prolog_flag(back_quotes, _)), t(set_prolog_flag(back_quotes, foo)), t(set_prolog_flag(back_quotes, _)), t(set_prolog_flag(back_quotes, 1)),
    forall(member(F, [codes, chars, string, symbol_char]), under(F)),
    set_prolog_flag(back_quotes, codes).

under(F) :-
    t(set_prolog_flag(back_quotes, F)), t(current_prolog_flag(back_quotes, _)),
    forall(member(A, ['f(`ab`)', 'a ` b', '`', '`+` + `', '+`(1)', '\'`\'', '0\'`', 'f(`a``b`)', '- `', '`a`', '[`x`|`y`]', 'a`', '`,`', '+`+']), t(term_to_atom(_, A))),
    op(700, xfx, '`'), t(term_to_atom(_, 'a ` b')), t(term_to_atom(_, 'a`b')), op(0, xfx, '`').

cycles :-
    forall(member(A, ['@(X, [X = f(X)])', '@(X, [foo])', '@(X, foo)', '@(X, [X=1|_])', '@(X, [X=1, X=2])', '@(X, [X=1|foo])', '@(f(X), [X=1, Y=2])', '@(X, _)',
                      '@(X, [_])', '@(X, [a-1])', '@(X, Y, Z)', '@(X)', '@', '@(1, [2=3])', '@(X, [X=Y, Y=f(X)])', '[@(X, [X=1])]', 'X = @(Y, [Y=1])', '@(@(X, [X=1]), [])']),
           r(A, [cycles(true)])),
    r('@(X, [X = f(X)])', [cycles(false)]), r('@(X, [X = f(Y)])', [cycles(true), variable_names(_)]), r('@(X, [X = f(X)])', []), r('@(X, [X = 1])', [cycles(on)]),
    t(term_string(_, '@(X, [X=1])')), t(term_string(_, '@(X, [X=1])', [cycles(true)])).

options :-
    forall(member(O, [[cycles(_)], [cycles(foo)], [dotlists(_)], [dotlists(foo)], [back_quotes(_)], [back_quotes(foo)], [back_quotes(1)], [cycles(foo), back_quotes(foo)],
                      [back_quotes(foo), cycles(foo)], [double_quotes(foo), back_quotes(foo)], [back_quotes(symbol_char)], [back_quotes(chars), double_quotes(atom)],
                      [back_quotes(string)], [double_quotes(string)], [double_quotes(chars)], [double_quotes(codes), back_quotes(codes)], [variables(_)], [variable_names(_)],
                      [syntax_errors(quiet)], [syntax_errors(error)], [syntax_errors(_)], [syntax_errors(1)]]),
           r('f(`a`, "b", X, _, Y, X)', O)),
    forall(member(O, [[syntax_errors(quiet)], [syntax_errors(error)], []]), r('f(X Y', O)),
    r('f(\'.\'(a, []), [b])', [dotlists(true)]), r('\'.\'(a, \'.\'(b, []))', [dotlists(true)]),
    t(term_to_atom(_, 'f(`a`, "b")')).

main :- flag, cycles, options.

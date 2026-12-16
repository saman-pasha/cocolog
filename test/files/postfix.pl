%  Postfix operators, as swipl 9.0.4 answers it. Run by BOTH systems, output
%  compared byte for byte. Written by the reasoning's loop from the
%  specification of NOTDONE.md's item (its coding/repo/notdone.pl):
%  each goal is read as text by each system and its answer printed.

'$o_dq'(codes).
'$o_prelude'([
    'op(200, xf, ff)',
    'op(200, yf, gg)',
    'op(300, xf, tf)',
    'op(500, xf, fv)',
    'op(800, xf, hi)',
    'op(1100, xf, hh)',
    'op(500, yfx, ip)',
    'op(200, xf, ip)',
    'op(200, fy, pq)',
    'op(200, xf, pq)',
    'op(200, fx, gx)'
]).
'$o_goals'([
    'term_to_atom(T, \'domain_error(operator_specifier, xf)\')',
    'term_to_atom(T, xf)',
    'term_to_atom(T, yf)',
    'term_to_atom(T, \'a ff\')',
    'term_to_atom(T, \'ff(a)\')',
    'term_to_atom(T, \'a gg gg\')',
    'term_to_atom(T, \'a ff ff\')',
    'term_to_atom(T, \'a ff ff b\')',
    'term_to_atom(T, \'x = a ff ff b\')',
    'term_to_atom(T, \'a ff gg\')',
    'term_to_atom(T, \'a gg ff\')',
    'term_to_atom(T, \'- a ff\')',
    'term_to_atom(T, \'- a gg\')',
    'term_to_atom(T, \'- a tf\')',
    'term_to_atom(T, \'x = a ff\')',
    'term_to_atom(T, \'x = a hi\')',
    'term_to_atom(T, \'a, b hh\')',
    'term_to_atom(T, \'a hh, b\')',
    'term_to_atom(T, \'x - a fv\')',
    'term_to_atom(T, \'gx a ff\')',
    'term_to_atom(T, \'a ff b\')',
    'term_to_atom(T, \'a ff(b)\')',
    'term_to_atom(T, \'f(a ff)\')',
    'term_to_atom(T, \'[a ff|T]\')',
    'term_to_atom(T, \'{a ff}\')',
    'term_to_atom(T, \'a ip\')',
    'term_to_atom(T, \'a ip ip\')',
    'term_to_atom(T, \'a ip = b\')',
    'term_to_atom(T, \'a ip, b\')',
    'term_to_atom(T, \'a ip hi\')',
    'term_to_atom(T, \'a ip ff\')',
    'term_to_atom(T, \'a ip - b\')',
    'term_to_atom(T, \'a ip | b\')',
    'format(atom(A), \'~q\', [ff(a)])',
    'format(atom(A), \'~q\', [gg(gg(a))])',
    'format(atom(A), \'~q\', [ff(1)])',
    'format(atom(A), \'~q\', [ff(-1)])',
    'format(atom(A), \'~q\', [ff(ff(a))])',
    'format(atom(A), \'~q\', [ff(-(a))])',
    'format(atom(A), \'~q\', [ff(-(1))])',
    'format(atom(A), \'~q\', [ff(ff)])',
    'format(atom(A), \'~q\', [ff+a])',
    'format(atom(A), \'~q\', [-(ff)])',
    'format(atom(A), \'~q\', [-(ff(a))])',
    'format(atom(A), \'~q\', [hi(a=b)])',
    'format(atom(A), \'~q\', [hi(a)=b])',
    'format(atom(A), \'~q\', [ff("s")])',
    'format(atom(A), \'~q\', [ff([])])',
    'format(atom(A), \'~q\', [ff(f(x))])',
    'format(atom(A), \'~q\', [\'++\'(a)])',
    'format(atom(A), \'~q\', [\'++\'(\'++\'(a))])',
    'term_to_atom(T, \'complex_term()\')',
    'findall(E, catch((\\+ \\+ op(_, _, _), E = none), error(E, _), true), L)',
    'op(P, xf, \',\')',
    'term_to_atom(T, \'permission_error(modify, operator, \\\',\\\')\')',
    'op(P, xf, \'|\')',
    'term_to_atom(T, \'permission_error(create, operator, \\\'|\\\')\')',
    'term_to_atom(T, \'[]\')',
    'term_to_atom(T, \'\\\'[]\\\'\')',
    'term_to_atom(T, {})',
    'op(0, xf, ff)',
    'findall(E, catch((\\+ \\+ current_op(_, _, _), E = none), error(E, _), true), L)',
    'term_to_atom(T, ip)',
    'term_to_atom(T, \'500 yfx\')',
    'term_to_atom(T, \'200 xf\')',
    'term_to_atom(T, \'- tf\')',
    'term_to_atom(T, \'tf(-)\')',
    'term_to_atom(T, \'- ff\')',
    'term_to_atom(T, \'-(ff)\')',
    'term_to_atom(T, \'modify_op()\')',
    'term_to_atom(T, \'a hi = b\')',
    'term_to_atom(T, =)',
    'term_to_atom(T, \'term_position(ArgFrom, OpTo, OpFrom, OpTo, [ArgPos])\')',
    'term_to_atom(T, \'a ff + b gg\')',
    'term_to_atom(T, \'term_position(0,11,5,6,[term_position(0,4,2,4,[0-1]),term_position(7,11,9,11,[7-8])])\')',
    'findall(E, catch((\\+ \\+ write_canonical(_), E = none), error(E, _), true), L)',
    'term_to_atom(T, \'ignore_ops(true)\')',
    'findall(E, catch((\\+ \\+ portray_clause(_), E = none), error(E, _), true), L)'
]).
'$o_limit'(10).
'$o_forms'([formal]).
main :-
    '$o_dq'(DQ), set_prolog_flag(double_quotes, DQ),
    '$o_prelude'(Ps), '$o_each'(Ps, pre, 1),
    '$o_goals'(Gs), '$o_each'(Gs, goal, 1).
'$o_each'([], _, _).
'$o_each'([T|Ts], K, I) :-
    '$o_one'(T, R),
    '$o_forms'(Fs),
    ( memberchk(full, Fs) -> '$o_say'(full, K, I, R) ; true ),
    '$o_formal'(R, F),
    ( memberchk(formal, Fs) -> '$o_say'(formal, K, I, F) ; true ),
    I1 is I + 1,
    '$o_each'(Ts, K, I1).
'$o_one'(Text, R) :-
    catch(term_to_atom(G, Text), E, true),
    (   nonvar(E)
    ->  R = unread(E)
    ;   '$o_limit'(N),
        catch(with_output_to(string(O),
                             ( findnsols(N, G, G, L) -> true ; L = [] )),
              E2, true),
        (   nonvar(E2)
        ->  R = error(E2)
        ;   R = answers(L, O)
        )
    ).
'$o_formal'(error(error(F, _)), error(F)) :- !.
'$o_formal'(unread(error(F, _)), unread(F)) :- !.
'$o_formal'(R, R).
'$o_say'(Form, K, I, R) :-
    copy_term(R, C),
    numbervars(C, 0, _),
    nl,
    write(Form), write('('), write(K), write(','), write(I), write(','),
    write_term(C, [quoted(true), ignore_ops(true), numbervars(true)]),
    write(').'), nl,
    flush_output.

%  A library's export the program CALLS is imported into user (cocolog
%  3.91.0), held to swipl 9.0.4. Run by BOTH SWI-Prolog and cocolog,
%  output compared byte for byte.
%
%  swipl's first call of a library export from user autoloads it into
%  user: current_predicate/1 names it from then on, current_module/1 its
%  library, and an unknown procedure's near names offer it, listed among
%  the program's. A library's own calls import nothing -- permutation/2
%  calls select/3 inside lists. Not here: a predicate whose first call
%  was a library's -- the member/2 library(print_message) calls to write
%  an unknown procedure's near names -- is not imported by the program's
%  later call in cocolog (NOTDONE.md). Through 3.90.0 cocolog's call imported
%  nothing, and only a load that named the library did (dwim_import.pl).
%
%  Everything is written to user_error, which both systems flush as each
%  message ends: the runner reads the two streams through one pipe.

main :-
    cp(member/2),
    aggregate_all(count, member(_, [a]), _),  % a goal user handed over
    cp(member/2),
    cp(delete/3),                    % nothing called yet
    unknown(delte(a, b, c)),
    delete([a], a, _),                % a library's clauses
    cp(delete/3),
    unknown(delte(a, b, c)),         % delete/3 near now
    cp(last/2),
    last([a], _),                    % a C row of cocolog's
    cp(last/2),
    unknown(lsat(a, b)),
    cp(nth1/3),                      % nth0/3 called, nth1/3 not
    nth0(0, [a], _),
    cp(nth0/3),
    cp(nth1/3),
    permutation([a, b], _),          % its select/3 is lists' own call
    cp(permutation/2),
    cp(select/3),
    unknown(selec(a, b, c)),
    maplist([X]>>sum_list([X], _), [1]),  % a lambda's body is user's
    cp(maplist/2),
    cp(sum_list/2),
    mod(pairs),
    pairs_keys([a-1], _),
    mod(pairs),
    cp(pairs_keys/2),
    cp(pairs_values/2),
    findall(Y, subtract([a, b], [a], Y), _),
    cp(subtract/3),
    once(max_list([1, 2], _)),
    cp(max_list/2),
    \+ \+ ord_union([a], [b], _),
    cp(ord_union/3),
    mod(ordsets),
    G = list_to_set([a], _),
    call(G),
    cp(list_to_set/2),
    unknown(list_to_sett(a, b)).

cp(PI) :-
    (   current_predicate(PI)
    ->  format(user_error, '~q: current~n', [PI])
    ;   format(user_error, '~q: none~n', [PI])
    ).

mod(M) :-
    (   current_module(M)
    ->  format(user_error, 'module ~q~n', [M])
    ;   format(user_error, 'no module ~q~n', [M])
    ).

unknown(G) :-
    catch(G, E, true),
    (   var(E)
    ->  format(user_error, 'no error: ~q~n', [G])
    ;   print_message(error, E)
    ).

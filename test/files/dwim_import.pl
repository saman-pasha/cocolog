%  An unknown procedure's near names include a library's exports the
%  program imported (cocolog 3.88.0), held to swipl 9.0.4. Run by BOTH
%  SWI-Prolog and cocolog, output compared byte for byte.
%
%  swipl's dwim_pred/2 (boot/dwim.pl) walks user and its import module
%  system, and user holds what a load imported into it: a library's
%  export is near once a use_module/1,2 named it -- its import list, or
%  all but its except/1 -- and listed among the program's, by arity and
%  then by name. Through 3.87.1 cocolog listed the system's and the
%  program's alone. What a CALL autoloads is not here: cocolog's call
%  imports nothing (COMPAT.md's current_predicate/1 row).
%
%  Everything is written to user_error, which both systems flush as each
%  message ends: the runner reads the two streams through one pipe.

main :-
    unknown(subtrac(a, b, c)),       % lists not imported: nothing
    unknown(lst(a, b)),
    use_module(library(lists), [last/2]),
    unknown(lst(a, b)),              % last/2, imported by name
    unknown(subtrac(a, b, c)),       % subtract/3 not among the names
    use_module(library(ordsets), except([ord_union/3])),
    unknown(ord_unoin(a, b, c)),     % ord_union/2 and /4, not /3
    unknown(ord_subtrac(a, b, c)),   % ord_subtract/3
    use_module(library(lists)),
    unknown(subtrac(a, b, c)),       % now all of lists: subtract/3
    unknown(sum_lsit(a, b)),         % sum_list/2, two swapped
    unknown(maxList(a, b)),          % max_list/2, separated differently
    use_module(library(pairs)),
    unknown(pairs_key(a, b)),        % pairs_keys/2, pairs_keys_values/3: no
    message_text.

unknown(G) :-
    catch(G, E, true),
    (   var(E)
    ->  format(user_error, 'no error: ~q~n', [G])
    ;   print_message(error, E)
    ).

%% the lines are the message's own: message_to_string/2's text has them too
message_text :-
    catch(lst(z, y), E, true),
    message_to_string(E, S),
    format(user_error, '[~w]~n', [S]).

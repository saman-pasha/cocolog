%% A suspended machine's turns, and the searches inside a goal (4.2.1).
%%
%% `cocolog step', `work' and `swarm' run a machine for --steps N inferences
%% and save it. findall/3, forall/2, aggregate_all/3, with_output_to/2,
%% call_limited/3 and their kin run their goal in a search of the engine's own,
%% which cannot be saved half way: a turn that ends inside one ends after it.
%% Through 4.2.0 the turn stopped the search. Where the goal was its clause's
%% first the machine was saved without it -- `first(N)' below answered
%% first(0), first(1), first(2) ... and a false forall/2 was proved -- and
%% elsewhere it was begun again every turn, its writes made once more, for
%% ever where it was longer than a turn.
%%
%% Each goal is run to its end in turns of 1 inference, which stops it at
%% every step there is, and of others; the answers are what `run' finds, and
%% what the goal wrote is in the store once. All of it over embedded stores.
%%
%% And a machine whose predicate another session writes between two turns goes on
%% where it stood (4.8.1): it named its place by a count of clauses through 4.8.0,
%% and gave an answer twice, or passed one by.
%%
%%     cocolog -s test/turns.pl        from the checkout root
:- use_module('test/prelude.pl').

main :-
    scratch(D),
    (   format(atom(Args), '--embed ~w/probe query true >/dev/null 2>&1', [D]), cocolog_run(Args, _, 0)
    ->  sh_join([D, '/turns.pl'], P), program(Ls), fixture(P, Ls),
        forall(member(N, [1, 3, 7, 40, 2000]), turns(D, P, N)),
        others(D)
    ;   skip('(this build carries no embedded store: make EMBED=0)')
    ),
    shl(['rm -rf ', D]),
    checks_done.

program([ 'ok(_, I) :- I < 40.',
          'warm(0) :- !.',
          'warm(K) :- K1 is K-1, warm(K1).',
          'first(N) :- findall(X, between(1, 60, X), L), length(L, N).',
          'later(N) :- warm(5), findall(X, between(1, 60, X), L), length(L, N).',
          'nope(P) :- member(P, [a, b]), all_ok(P).',
          'all_ok(P) :- forall(between(1, 60, I), ok(P, I)).',
          'yes(P) :- member(P, [a, b]), all_yes(P).',
          'all_yes(P) :- forall(between(1, 60, I), I < 100), atom(P).',
          'agg(S) :- aggregate_all(sum(X), between(1, 60, X), S).',
          'out(S) :- with_output_to(atom(S), ( member(X, [1, 2, 3]), warm(9), write(X), fail ; true )).',
          'notes(N) :- forall(between(1, 30, I), assertz(note(I))), findall(I, note(I), L), length(L, N).',
          'later_notes(N) :- warm(3), forall(between(1, 30, I), assertz(more(I))), findall(I, more(I), L), length(L, N).',
          'limited(R) :- call_with_inference_limit(warm(1000), 50, R).',
          'fenced(R) :- call_limited(warm(100000), 5000, R).',
          'nest(Ls) :- findall(L, ( member(Y, [1, 2, 3]), findall(X, between(1, Y, X), L) ), Ls).',
          'ball(E) :- catch(findall(X, ( member(X, [1, 2, 3]), warm(6), X > 2, throw(thrown(X)) ), _), E, true).',
          'bags(X-L) :- bagof(Y, member(X-Y, [a-1, b-2, a-3]), L).' ]).

%% the goals, and what `run' answers for each, in its order
goal(first, 'first(_)', ['first(60)']).
goal(later, 'later(_)', ['later(60)']).
goal(nope, 'nope(_)', []).
goal(yes, 'yes(_)', ['yes(a)', 'yes(b)']).
goal(agg, 'agg(_)', ['agg(1830)']).
goal(out, 'out(_)', ['out(\'123\')']).
goal(notes, 'notes(_)', ['notes(30)']).
goal(later_notes, 'later_notes(_)', ['later_notes(30)']).
goal(limited, 'limited(_)', ['limited(inference_limit_exceeded)']).
goal(fenced, 'fenced(_)', ['fenced(inference_limit_exceeded)']).
goal(nest, 'nest(_)', ['nest([[1],[1,2],[1,2,3]])']).
goal(ball, 'ball(_)', ['ball(thrown(3))']).
goal(bags, 'bags(_)', ['bags(a-[1,3])', 'bags(b-[2])']).

turns(D, P, N) :-
    sh_join(['turns of ', N], T), section(T),
    cocolog(C), sh_join([D, '/k', N], K), sh_join([C, ' --embed ', K, ' '], Base),
    shl([Base, 'consult ', P, ' > /dev/null 2>&1']),
    forall(goal(M, G, Want),
           (   shl([Base, 'start ', M, ' "', G, '" > /dev/null 2>&1']),
               ( sh_join(['timeout 20 ', Base, '--answers 0 --steps ', N, ' work w ', M, ' > /dev/null 2>&1'], Work), sh_exit(Work, E) -> true ; E = none ),
               shl_atom([Base, 'answers ', M, ' 2>&1 | sed -n "s/^ *[0-9][0-9]*\\. //p"'], Out),
               ( Out == '' -> Got = [] ; atomic_list_concat(Got, '\n', Out) ),
               check(M, E-Got, 0-Want) )),
    shl_atom([Base, 'query "findall(I, note(I), L), length(L, A), findall(I, more(I), M), length(M, B), writeq([A, B]), nl" 2>/dev/null | head -n 1'], Kept),
    check('what the two wrote is there once', Kept, '[30,30]').

%% ---- another session's writes between two turns ------------------------------------
%%
%% p/1 holds 1 to 6. A machine runs until it has given two answers, another process
%% writes p/1, and the machine is run to its end: the call goes on over what stood
%% when it began, less what is gone
others(D) :-
    section('another session writes what a suspended call is open on'),
    sh_join([D, '/others.pl'], P),
    fixture(P, [ ':- dynamic p/1.', 'p(1).', 'p(2).', 'p(3).', 'p(4).', 'p(5).', 'p(6).',
                 'spin(0) :- !.', 'spin(N) :- M is N - 1, spin(M).',
                 'q(X) :- p(X), spin(40).',
                 'took(X) :- retract(p(X)), spin(40).',
                 'said(X) :- clause(p(X), true), spin(40).',
                 'pairs(X, Y) :- p(X), X < 3, p(Y), spin(40).' ]),
    forall(member(Says-G-Other-Want-Left,
                  [ 'one put in front and one ahead gone'-'q(_)'-'asserta(p(0)), retract(p(5))'-[1, 2, 3, 4, 6]-[0, 1, 2, 3, 4, 6],
                    'the ones it has passed gone'-'q(_)'-'retract(p(1)), retract(p(2))'-[1, 2, 3, 4, 5, 6]-[3, 4, 5, 6],
                    'the last gone, and one put after it'-'q(_)'-'retract(p(6)), assertz(p(7))'-[1, 2, 3, 4, 5]-[1, 2, 3, 4, 5, 7],
                    'all it had yet to try gone'-'q(_)'-'forall(member(X, [4, 5, 6]), retract(p(X))), assertz(p(8)), asserta(p(9))'-[1, 2, 3]-[9, 1, 2, 3, 8],
                    'a walk of retract/1'-'took(_)'-'asserta(p(0)), retract(p(5))'-[1, 2, 3, 4, 6]-[0],
                    'a walk of clause/2'-'said(_)'-'retract(p(1)), asserta(p(0)), assertz(p(7))'-[1, 2, 3, 4, 5, 6]-[0, 2, 3, 4, 5, 6, 7],
                    'two calls open on it, and one that begins after'-'pairs(_, _)'-'asserta(p(0)), retract(p(6))'
                        -[1-1, 1-2, 1-3, 1-4, 1-5, 2-0, 2-1, 2-2, 2-3, 2-4, 2-5]-[0, 1, 2, 3, 4, 5] ]),
           (   other_store(D, P, G, K), shl([K, 'query "', Other, '" > /dev/null 2>&1']),
               shl([K, '--answers 0 --steps 60 work w m > /dev/null 2>&1']),
               given(K, Got), holds(K, Kept),
               check(Says, Got/Kept, Want/Left) )),
    %% in pieces: whichever takes the rest of p/1 has its place by its rows as well
    other_store(D, P, 'q(_)', K2),
    shl([K2, 'split m > /dev/null 2>&1; ', K2, 'query "asserta(p(0)), retract(p(5))" > /dev/null 2>&1']),
    pool_of_one(K2),
    given(K2, Got2), check('the query split before the write', Got2, [1, 2, 3, 4, 6]),
    %% and what is this store's stays in it
    other_store(D, P, 'q(_)', K3), cocolog(C),
    sh_join([D, '/k_there'], T3), shl(['rm -rf ', T3]), sh_join([C, ' --embed ', T3, ' '], K4),
    shl([K3, 'dump ', D, '/a.dump > /dev/null 2>&1; ', K4, 'restore ', D, '/a.dump > /dev/null 2>&1; ', K4, 'dump ', D, '/b.dump > /dev/null 2>&1']),
    ( sh_join(['cmp -s ', D, '/a.dump ', D, '/b.dump'], Cmp), sh_exit(Cmp, 0) -> Same = same ; Same = differ ),
    check('restored elsewhere, the two dump the same bytes', Same, same),
    shl([K4, '--answers 0 --steps 60 work w m > /dev/null 2>&1']),
    given(K4, Got4), check('  and the machine goes on there', Got4, [1, 2, 3, 4, 5, 6]).

%% every piece there is run to its end, by a pool of one
pool_of_one(Base) :- sh_join(['timeout 60 ', Base, '--split --answers 0 --steps 60 work W > /dev/null 2>&1'], Cmd), sh_exit(Cmd, _).

%% a store of its own with G's machine two answers on
other_store(D, P, G, Base) :-
    cocolog(C), sh_join([D, '/k_others'], K), sh_join([C, ' --embed ', K, ' '], Base),
    shl(['rm -rf ', K, '; ', Base, 'consult ', P, ' > /dev/null 2>&1; ', Base, 'start m "', G, '" > /dev/null 2>&1']),
    shl(['i=0; while [ $i -lt 40 ] && [ "$(', Base, 'answers m 2>/dev/null | grep -c "^ ")" -lt 2 ]; do ', Base, '--steps 30 step m > /dev/null 2>&1; i=$((i+1)); done']).

%% the arguments of the answers the store has of m, in order; and what p/1 holds
given(Base, Xs) :-
    shl_atom([Base, 'answers m 2>/dev/null | sed -n "s/^ *[0-9][0-9]*\\. //p"'], Out),
    ( Out == '' -> Xs = [] ; atomic_list_concat(Ls, '\n', Out), findall(X, ( member(L, Ls), term_to_atom(T, L), T =.. [_|As], ( As = [X] -> true ; As = [A, B], X = A-B ) ), Xs) ).
holds(Base, Xs) :-
    shl_atom([Base, 'query "findall(X, p(X), L), writeq(L), nl" 2>/dev/null | head -n 1'], Out), term_to_atom(Xs, Out).

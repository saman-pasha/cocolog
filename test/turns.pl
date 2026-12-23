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
%%     cocolog -s test/turns.pl        from the checkout root
:- use_module('test/prelude.pl').

main :-
    scratch(D),
    (   format(atom(Args), '--embed ~w/probe query true >/dev/null 2>&1', [D]), cocolog_run(Args, _, 0)
    ->  sh_join([D, '/turns.pl'], P), program(Ls), fixture(P, Ls),
        forall(member(N, [1, 3, 7, 40, 2000]), turns(D, P, N))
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

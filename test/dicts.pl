%% Dicts, where swipl has nothing to compare with (5.0.0).
%%
%% What a dict is, reads as and answers is held to swipl 9.0.4 by
%% test/files/dict_syntax.pl, dict_write.pl, dict_preds.pl and dict_dot.pl. Here
%% is what is cocolog's own: a dict in the knowledge base, whose keys stand in
%% the standard order whichever process wrote it -- never in the order a
%% process met its atoms --, in a machine frozen at every step, in a channel, a
%% thread and a task; under a collection every 2000 cells; the goals a command
%% line gives; and a load's reports.
%%
%%     cocolog -s test/dicts.pl        from the checkout root
:- use_module('test/prelude.pl').
:- use_module(library(thread)).

main :-
    scratch(D),
    crossings,
    typed(D),
    reported(D),
    tortured,
    (   format(atom(Args), '--embed ~w/probe query true >/dev/null 2>&1', [D]), cocolog_run(Args, _, 0)
    ->  sh_join([D, '/dicts.pl'], P), program(Ls), fixture(P, Ls),
        stored(D, P),
        forall(member(N, [1, 3, 40]), turns(D, P, N))
    ;   format("  SKIP this build carries no embedded store: make EMBED=0~n", [])
    ),
    shl(['rm -rf ', D]),
    checks_done.

program([ 'p(_{name:ann, age:41}).', 'p(person{name:bob, age:7, 3:x}).', 'p(person{}).',
          'A.twice() := X :- X is A.age * 2.',
          'names(Ns) :- findall(N, ( p(D), get_dict(name, D, N) ), Ns).',
          'twice(T) :- p(D), get_dict(name, D, bob), T = D.twice().',
          'grown(0, D, D) :- !.',
          'grown(N, D0, D) :- N1 is N - 1, grown(N1, D0.put(k, N).put(N, v), D).',
          'grow(D) :- grown(6, x{a:s}, D).',
          'counted(N) :- C = c{n:0}, forall(between(1, 20, _), ( N0 = C.n, N1 is N0 + 1, nb_set_dict(n, C, N1) )), N = C.n.',
          'undone(X) :- D = d{n:0}, ( b_set_dict(n, D, 1), fail ; b_set_dict(m, d{m:1}, 2), X = D.n ).',
          'walked(K-V) :- get_dict(K, x{b:2, a:1, 9:3}, V).' ]).

%% ---- to another task, thread and channel, and back -------------------------------

crossings :-
    section('a dict crosses'),
    D = point{y:2, x:"s", 3:[_{}, f(_{k:1.5})]},
    channel_new(C), channel_send(C, D), channel_recv(C, D1), same('a channel', D1, D),
    thread_create(told(D, C), T), channel_recv(C, D2), thread_join(T, S), check('a thread''s end', S, true), same('a thread', D2, D),
    async_run(tasked(D, _, _), tasked(_, D3, D4)), same('a task''s answer', D3, D), same('a green channel', D4, D),
    run_isolated(isolated(D), R), check('an isolated run', R, true),
    nb_setval(dicts_g, D), nb_getval(dicts_g, D5), same('a global', D5, D), nb_setval(dicts_g, []),
    findall(D, true, [D6]), same('findall/3', D6, D).
same(What, A, B) :- ( A =@= B -> check(What, same, same) ; check(What, A, B) ).
tasked(D, X, Y) :-
    go(told_back(D, _), F), await(F, told_back(_, X)),
    channel(2, G), channel_send(G, D), channel_recv(G, Y).
told(D, C) :- channel_send(C, D).
isolated(D) :- D.y == 2.
told_back(D, D).

%% ---- what is typed ----------------------------------------------------------------

typed(D) :-
    section('a goal typed at a command line is expanded, as a clause is'),
    one('query', 'X = _{a:1}.a, writeq(X), nl', A1), check('query', A1, '1'),
    one('query', 'catch(X = _{a:1}.b, error(E, _), true), print(E), nl, X = 1', A2),
    check('  a key it has not got', A2, 'existence_error(key,b,_1{a:1})'),
    one('query', 'X = x{a:1}.put(b, 2).put(_{a:3}), writeq(X), nl', A3), check('  two put/2s', A3, 'x{a:3,b:2}'),
    one('query', 'forall(member(X, [_{a:1}, _{a:2}]), ( writeq(X.a), nl ))', A4), check('  inside forall/2', A4, '1'),
    sh_join([D, '/typed.pl'], P), fixture(P, ['t :- X = q{a:1}.a, writeq(X), nl.']),
    cocolog_run_text(['run ', P, ' t'], A5), check('a file''s clause', A5, '1'),
    cocolog(C),
    true, shl_atom(['printf ''X = _{a:1}.a, Y = X.\\n'' | ', C, ' 2>/dev/null | grep -c "Y = 1"'], A6), check('the toplevel', A6, '1').

one(Verb, Goal, Line) :-
    cocolog(C), shl_atom([C, ' ', Verb, ' "', Goal, '" 2>&1 | head -n 1 | sed "s/_G*[0-9][0-9]*{/_1{/"'], Line).
cocolog_run_text(Parts, Text) :- cocolog(C), shl_atom([C, ' '|Parts], Text).

%% ---- a load's reports --------------------------------------------------------------

reported(D) :-
    section('a load says what is wrong and goes on'),
    sh_join([D, '/bad.pl'], P),
    fixture(P, [ 'x{a:1}.', 'q :- x{a:1}.', 'r(x{a:1, a:2}).', 's(x{f(x):1}).', 't(x {a:1}).', 'u(1).',
                 ':- u(_{a:1}.b).', 'v(D) :- u(D.a).', 'X.w := 1.', 'main :- forall(clause(u(X), true), ( writeq(X), nl )).' ]),
    %% as swipl 9.0.4 writes them, the names of variables and the path aside
    cocolog(C),
    shl_atom(['cd ', D, ' && ', C, ' --no-backtrace run bad.pl main 2>&1 >/dev/null | sed -e "s/_G*[0-9][0-9]*/_1/g" -e "s#[^ ]*/bad.pl#bad.pl#"'], E0),
    atomic_list_concat(Es, '\n', E0),
    reports(Want),
    ( Es == Want -> check('the reports', same, same) ; check('the reports', Es, Want) ),
    cocolog_run_text(['run ', P, ' main 2>/dev/null'], Out), check('what stood', Out, '1').

reports([ 'ERROR: bad.pl:1:',
          'ERROR:    Type error: `callable\' expected, found `x{a:1}\' (a dict)',
          'ERROR: bad.pl:2:',
          'ERROR:    Type error: `callable\' expected, found `x{a:1}\' (a dict)',
          'ERROR: bad.pl:3:12: Syntax error: duplicate_key(a)',
          'ERROR: bad.pl:4:5: Syntax error: colon_expected',
          'ERROR: bad.pl:5:4: Syntax error: Operator expected',
          'ERROR: bad.pl:7:',
          'ERROR:    \'$get_dict_ex\'/3: key `b\' does not exist in _1{a:1}',
          'Warning: bad.pl:7:',
          'Warning:    Goal (directive) failed: user:(\'.\'(_1{a:1},b,_1),u(_1))',
          'Warning: bad.pl:9:',
          'Warning:    Singleton variables: [X]',
          'ERROR: bad.pl:9:',
          'ERROR:    compound_name_arguments/3: Type error: `compound\' expected, found `w\' (an atom)' ]).

%% ---- every step of the engine -------------------------------------------------------

tortured :-
    section('the same answers under a collection every 2000 cells, a freeze at each, and no environments'),
    forall(member(F, [dict_preds, dict_dot, dict_write, dict_syntax]),
           forall(member(Env, ['COCOLOG_GC_CELLS=2000', 'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2', 'COCOLOG_ENV=0']),
                  ( ran('', F, A), ran(Env, F, B), sh_join([F, ' ', Env], T), ( A == B -> check(T, same, same) ; check(T, differ, same) ) ))).
%% the names of variables nobody bound are heap positions
ran(Env, F, Sum) :-
    cocolog(C),
    shl_atom([Env, ' LC_ALL=C.UTF-8 ', C, ' run test/files/', F, '.pl main 2>&1 | sed "s/_G*[0-9][0-9]*/_/g" | cksum'], Sum).

%% ---- the knowledge base ---------------------------------------------------------------

stored(D, P) :-
    section('in the knowledge base'),
    cocolog(C),
    sh_join([C, ' --embed ', D, '/k1 '], K1), sh_join([C, ' --embed ', D, '/k2 '], K2),
    shl([K1, 'consult ', P, ' > /dev/null 2>&1']),
    shl_atom([K1, 'query "names(L), writeq(L), nl" 2>&1 | head -n 1'], N1), check('another process reads them', N1, '[ann,bob]'),
    shl_atom([K1, 'query "twice(T), writeq(T), nl" 2>&1 | head -n 1'], N2), check('  and calls a function on one', N2, '14'),
    %% the second meets its atoms the other way round
    forall(member(K-G, [ K1-'member(_, [zeta, alpha, mu]), assertz(q(x{alpha:1, mu:2, zeta:3, 10:a, 9:b}))',
                         K2-'member(_, [mu, zeta, alpha]), assertz(q(x{zeta:3, 9:b, 10:a, mu:2, alpha:1}))' ]),
           shl([K, 'forget q 1 > /dev/null 2>&1; ', K, 'query "once((', G, '))" > /dev/null 2>&1'])),
    forall(member(K-F, [K1-a, K2-b]),
           shl([K, 'dump ', D, '/', F, '.dump > /dev/null 2>&1; grep "alpha" ', D, '/', F, '.dump > ', D, '/', F, '.q'])),
    shl_atom(['cut -f 3- ', D, '/a.q | md5sum'], S1), shl_atom(['cut -f 3- ', D, '/b.q | md5sum'], S2),
    shl_atom(['wc -l < ', D, '/a.q | tr -d " "'], L1),
    check('two processes write one dict in the same bytes', L1-S1, '1'-S2),
    shl_atom([K2, 'query "q(X), forall(member(K, [alpha, mu, zeta, 9, 10]), ( get_dict(K, X, V), write(V) )), nl" 2>&1 | head -n 1'], N3),
    check('each key found by a third', N3, '123ba'),
    shl_atom([K2, 'query "retract(q(x{mu:2, zeta:3, alpha:1, 9:b, 10:a})), \\\\+ q(_), writeq(gone), nl" 2>&1 | head -n 1'], N4),
    check('and a clause taken back by one written in another order', N4, gone).

%% ---- a machine frozen in its turns ----------------------------------------------------------

goal(names, 'names(_)', ['names([ann,bob])']).
goal(twice, 'twice(_)', ['twice(14)']).
goal(grow, 'grow(_)', ['grow(x{1:v,2:v,3:v,4:v,5:v,6:v,a:s,k:1})']).
goal(counted, 'counted(_)', ['counted(20)']).
goal(undone, 'undone(_)', ['undone(0)']).
goal(walked, 'walked(_)', ['walked(9-3)', 'walked(a-1)', 'walked(b-2)']).

turns(D, P, N) :-
    sh_join(['turns of ', N], T), section(T),
    cocolog(C), sh_join([D, '/t', N], K), sh_join([C, ' --embed ', K, ' '], Base),
    shl([Base, 'consult ', P, ' > /dev/null 2>&1']),
    forall(goal(M, G, Want),
           (   shl([Base, 'start ', M, ' "', G, '" > /dev/null 2>&1']),
               ( sh_join(['timeout 60 ', Base, '--answers 0 --steps ', N, ' work w ', M, ' > /dev/null 2>&1'], Work), sh_exit(Work, E) -> true ; E = none ),
               shl_atom([Base, 'answers ', M, ' 2>&1 | sed -n "s/^ *[0-9][0-9]*\\. //p"'], Out),
               ( Out == '' -> Got = [] ; atomic_list_concat(Got, '\n', Out) ),
               check(M, E-Got, 0-Want) )).

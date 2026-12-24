%% LIBRARY 64 -- dicts: records with names for their fields
%%
%%     ./cocolog run tutorials/library/64-dicts.pl main
%%
%% `person{name: ann, age: 41}' is ONE TERM, as swipl's is: a tag and a set of keys,
%% each with its value. A key is an atom or a small integer, no key is there twice, and
%% the order they are written in says nothing: a dict keeps them sorted. `_{...}' is a
%% dict whose tag is not given. The keys stand right after the brace, and the brace
%% right after the tag, with no space.
%%
%%   Dict.key           the key's value; an error where the dict has no such key
%%   Dict.get(key)      the value, or a failure;  .get(key, Default) the default instead
%%   Dict.put(key, V)   a NEW dict with the key's value V;  .put(New) with all of New's
%%
%% A DOT IS A CALL MADE BEFORE THE GOAL IT IS WRITTEN IN. `X is D.a + D.b' is two calls
%% and then the arithmetic, and a dot in a clause's head is called as the clause is
%% entered. A program can define functions of its own on a dict of its tag, below.
%%
%% The predicates do the same without the dot, and take a key that is not known yet:
%% dict_pairs/3 (a dict and its Key-Value list, either way round), get_dict/3, put_dict/3,4,
%% del_dict/4, `:<'/2 (the left's keys are in the right with these values). In a program
%% that reads other people's data -- a request, a line of a file -- they are the plainer way.
%%
%% library(dicts) works on lists of dicts, as rows: dicts_join/3, dicts_slice/3. It is
%% loaded by the first call.
%%
%% A dict goes where any term goes: into the knowledge base, a channel, a task, a machine
%% frozen in the middle of a proof.

%% ---- a function of the program's own, for dicts of the tag `point' --------------
%% M is the dict it is called on. `V.scaled(2)' calls point:scaled(2, V, Value): swipl
%% wants the clauses in a module of the tag's name, a file of its own that begins with
%% `:- module(point, []).', and cocolog, whose modules share one space of names, takes
%% them from any file.
M.scaled(F) := point{x: X, y: Y} :- X is M.x * F, Y is M.y * F.
M.dist() := L :- L is sqrt(M.x * M.x + M.y * M.y).

%% ---- rows as facts ------------------------------------------------------------
order(_{id: 1, customer: ann, total: 30}).
order(_{id: 2, customer: bob, total: 12}).
order(_{id: 3, customer: ann, total: 8}).

spent(Customer, Sum) :-
    %% the dots are written where O is known: one in findall/3's template would be
    %% called before the search
    findall(T, ( order(O), O.customer == Customer, T = O.total ), Ts),
    sum_list(Ts, Sum).

%% options with defaults: what the caller gave over what is usual
settings(Given, Settings) :-
    Settings = _{retries: 3, wait: 100}.put(Given).

main :-
    format("-- a record~n"),
    P = person{name: ann, age: 41},
    must('a field', P.name, ann),
    must('the order of the keys says nothing', person{age: 41, name: ann}, P),
    Older = P.put(age, 42),
    must('a new dict', Older, person{age: 42, name: ann}),
    must('  and the first is what it was', P.age, 41),

    format("~n-- a key that may not be there~n"),
    must('get/2 with a default', P.get(phone, none), none),
    ( X1 = P.get(phone) -> must('get/1', X1, nothing) ; must('get/1 fails', fails, fails) ),
    catch(( X2 = P.phone, must('a dot', X2, nothing) ), error(E, _), must('a dot raises', E, existence_error(key, phone, P))),

    format("~n-- without the dot~n"),
    dict_pairs(D, row, [b-2, a-1]), must('from pairs', D, row{a: 1, b: 2}),
    dict_pairs(P, T, Ps), must('to pairs', T-Ps, person-[age-41, name-ann]),
    findall(K, get_dict(K, D, _), Ks), must('every key', Ks, [a, b]),
    ( _{name: N} :< P -> must('a part of it matched', N, ann) ; fail ),

    format("~n-- rows~n"),
    spent(ann, A), must('ann spent', A, 38),
    settings(_{wait: 5}, S), must('the settings', S.retries/S.wait, 3/5),
    dicts_join(id, [r{id: 1, name: ann}, r{id: 2, name: bob}], [r{id: 1, total: 30}], Js),
    must('library(dicts)', Js, [r{id: 1, name: ann, total: 30}, r{id: 2, name: bob}]),

    format("~n-- a function of its own~n"),
    V = point{x: 3, y: 4},
    must('scaled/1', V.scaled(2), point{x: 6, y: 8}),
    must('and dist/0 of that', V.scaled(2).dist(), 10.0),

    format("~n-- in the knowledge base~n"),
    assertz(seen(P)), retract(seen(Q)), must('a clause of one', Q, P),

    format("~ndone~n").

%% ---- the two helpers every lesson here carries ------------------------
%% REPEATED ON PURPOSE, in every file. A tutorial you can copy anywhere and
%% run is worth six duplicated lines; a tutorial that needs a support
%% library beside it is a tutorial that stops working the moment it is
%% moved.
%% `must/3' IS WHY THESE FILES ARE TESTS. Every claim a lesson makes is a
%% goal that has to hold: get it wrong and `main' FAILS, loudly, naming
%% both answers. A tutorial that prints whatever it computed is a tutorial
%% that goes quietly wrong the day the language changes underneath it.
must(Label, Got, Want) :-
    (   Got == Want
    ->  format("   ~w = ~q~n", [Label, Got])
    ;   format("   ~w = ~q  BUT THIS LESSON SAYS ~q~n", [Label, Got, Want]),
        fail
    ).

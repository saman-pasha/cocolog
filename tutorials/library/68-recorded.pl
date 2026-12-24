%% LIBRARY 68 -- terms kept under a key: the recorded database
%%
%%     ./cocolog run tutorials/library/68-recorded.pl main
%%
%% recordz(Key, Term, Ref) keeps a copy of Term under Key and hands back a reference to it;
%% recorded(Key, Term, Ref) finds what is there, erase(Ref) takes one away. It is swipl's
%% oldest store and a first call loads it (library/recorded.pl, 5.3.0).
%%
%% WHEN IT IS THE RIGHT ONE: when you must name ONE entry again -- this job, not a job that
%% looks like it. A clause has no name: retract(job(X)) takes the first that matches.
%% FOR ANYTHING ELSE write facts and assertz/1: they are indexed on every argument, and a
%% record is found by its key alone.

main :-
    format("~n-- a queue whose jobs are told apart~n"),
    recordz(jobs, job(mail, ada), A), recordz(jobs, job(mail, ada), B), recordz(jobs, job(print, page)),
    ( A == B -> Same = yes ; Same = no ),
    must('two jobs that say the same have two references', Same, no),
    findall(J, recorded(jobs, J), Js),
    must('in the order they came', Js, [job(mail, ada), job(mail, ada), job(print, page)]),
    erase(B),
    findall(R, recorded(jobs, job(mail, ada), R), Rs),
    must('erase/1 takes the one it was given, and the first is there still', Rs, [A]),
    recorda(jobs, job(urgent, fire)),
    recorded(jobs, First), !,
    must('recorda/2 puts one before the others', First, job(urgent, fire)),
    rest(A).

rest(A) :-
    format("~n-- what a reference is good for~n"),
    instance(A, T),
    must('instance/2 says what it names', T, job(mail, ada)),
    recorded(K, _, A),
    must('and recorded/3 under which key', K, jobs),
    erase(A),
    ( recorded(jobs, job(mail, _)) -> Mail = left ; Mail = none ),
    must('erased, it is gone', Mail, none),

    format("~n-- a key is an atom, an integer, or a compound's name and arity~n"),
    recordz(size(large, red), 42),
    recorded(size(_, _), N1), recorded(size(small, blue), N2),
    must('size/2 is one key, whatever its arguments', N1-N2, 42-42),
    findall(Key, current_key(Key), Keys0),
    length(Keys0, HowMany),
    must('current_key/1 walks them', HowMany, 2),

    format("~n-- a copy, with variables of its own~n"),
    recordz(rule, same(X, X, _)),
    recorded(rule, same(1, S, U)),
    must('what was one variable is one again', S, 1),
    ( var(U) -> Free = yes ; Free = no ),
    must('and the other is free', Free, yes),

    format("~n   THE RECORDS ARE FACTS OF YOUR PROGRAM. Under --kb or --embed they are~n"),
    format("   written with the transaction, taken back by a rollback, and there for~n"),
    format("   the next process, references and all. swipl's are gone with the process.~n~n"),
    forall(recorded(_, _, Ref), erase(Ref)),
    format("done~n").

show(Label, Value) :- format("   ~w = ~q~n", [Label, Value]).

must(Label, Got, Want) :-
    (   Got == Want
    ->  show(Label, Got)
    ;   format("   ~w = ~q  BUT THIS LESSON SAYS ~q~n", [Label, Got, Want]),
        fail
    ).

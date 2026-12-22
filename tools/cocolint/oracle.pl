%% oracle.pl -- the collision oracle: which of a program's predicates the
%% knowledge base actually calls its own.
%%
%% TIER 1 ONLY, and it NEVER CALLS THE CANDIDATE. It is consulted after the
%% file under test and asks the store one question, so a program that loops,
%% throws or reads a file cannot affect the answer.
%%
%%     cocolog --local run CANDIDATE.pl tools/cocolint/oracle.pl coco_oracle
%%
%% HOW IT SEES A COLLISION. `'$predicates'/1' answers the program's own
%% predicates, those of a library's read left out (`library' and not `own').
%% A program's definition of a name of swipl's libraries, of the engine's, of
%% a preloaded library's or of a loaded object's is its own since 4.0.0, and
%% present; one the load refused -- an ISO name's, or a name the file imports
%% by name -- is ABSENT, and so is one that joined a library file with no
%% module/2, whose record it is. (Through 3.93.3 a program's step/4 landed in
%% aggregate.pl's record and was absent too.)
%%
%% THE SET DIFFERENCE GOES IN THE SAFE DIRECTION: collisions are DECLARED
%% minus VISIBLE, so an extra visible name can never hide one.
%%
%% THE BLIND SPOT, STATED. A control construct the step runs in place creates
%% a record with library = 0, so it is VISIBLE here while its clauses are
%% dead. That is what lint.pl's N3 is for; neither mechanism is sound alone.
%%
%% EVERY CALL HERE IS `system:' QUALIFIED (3.1.0), because the candidate is
%% consulted into the same program: a candidate that defines format/2 or
%% msort/2 takes the name over, and an unqualified call would run the
%% candidate's clauses -- which this file promises never to do -- and print
%% nothing. `system:G' is the builtin whoever defined G, as swipl's is; the
%% walk over the list is a predicate of the oracle's own for the same reason
%% (a candidate's member/2 is what a plain call here would run).
%%
%% AND IT IS --local ONLY. coco_b_predicates warms the store before
%% enumerating, so under --kb or --embed every predicate any other process
%% wrote to that base joins the answer and the difference stops being about
%% this file.

coco_oracle :-
    system:findall(N/A, system:current_predicate(N/A), L0),
    system:msort(L0, L),
    coco_oracle_names(L),
    system:write(coco_oracle_end), system:nl.

coco_oracle_names([]).
coco_oracle_names([N/A|T]) :-
    system:format("coco_oracle_name ~q ~w~n", [N, A]),
    coco_oracle_names(T).

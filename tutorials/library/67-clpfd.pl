%% LIBRARY 67 -- library(clpfd): equations over the integers
%%
%%     ./cocolog run tutorials/library/67-clpfd.pl main
%%
%% `X is Y+1' works one way and wants Y. `X #= Y+1' is the equation: it finds either of the two
%% from the other, and where it can find neither it keeps what it knows and waits. A problem
%% is then written in three steps, always the same:
%%
%%   1. the variables and their domains          Vars ins 0..9
%%   2. what must hold of them                   all_different(Vars), A+B #= C, X #\= Y
%%   3. the search for values that do            label(Vars), labeling([ff], Vars)
%%
%% THE CONSTRAINTS COME BEFORE THE SEARCH. Each one takes out of the domains what cannot be, and
%% again whenever a domain it speaks of gets smaller, so most of the values are never tried.
%%
%% THE LANGUAGE. `#=' `#\=' `#<' `#>' `#=<' `#>=' compare two expressions of + - * // mod rem abs
%% min max ^. `X in 1..5 \/ 8' and `Vars ins 0..9' give domains. #/\ #\/ #\ #==> #<==> join
%% constraints, and `B #<==> (X #> 3)' makes one a 0 or a 1 that can be counted. Of many at
%% once: all_distinct/1, sum/3, scalar_product/4, tuples_in/2, element/3, circuit/1,
%% cumulative/2, automaton/3, global_cardinality/2.
%%
%% This is swipl's own library, lib/swipl/clpfd.pl, unchanged, over attributed variables
%% (lesson 66). One thing differs underneath: an integer here has 64 bits, and a product past
%% them raises evaluation_error(int_overflow) where swipl goes on with a bignum. No answer is
%% wrong for it.

:- use_module(library(clpfd)).
:- set_prolog_flag(double_quotes, codes).

%% ---- a definition that runs both ways ---------------------------------------------------
fact(0, 1).
fact(N, F) :- N #> 0, N1 #= N-1, F #= N*F1, fact(N1, F1).

%% ---- a sum in letters --------------------------------------------------------------------
send([S,E,N,D] + [M,O,R,E] = [M,O,N,E,Y]) :-
    Vars = [S,E,N,D,M,O,R,Y], Vars ins 0..9, all_different(Vars),
    S*1000 + E*100 + N*10 + D + M*1000 + O*100 + R*10 + E #= M*10000 + O*1000 + N*100 + E*10 + Y,
    M #\= 0, S #\= 0.

%% ---- queens ----------------------------------------------------------------------------------
queens(N, Qs) :- length(Qs, N), Qs ins 1..N, safe(Qs), labeling([ff], Qs).
safe([]).
safe([Q|Qs]) :- no_attack(Q, Qs, 1), safe(Qs).
no_attack(_, [], _).
no_attack(Q, [Q1|Qs], D) :- Q #\= Q1, abs(Q-Q1) #\= D, D1 is D+1, no_attack(Q, Qs, D1).

%% ---- sudoku: rows, columns and blocks all distinct, and no search written ------------------------
sudoku(Rows) :-
    append(Rows, Vs), Vs ins 1..9, maplist(all_distinct, Rows),
    transpose(Rows, Columns), maplist(all_distinct, Columns),
    Rows = [A, B, C, D, E, F, G, H, I], blocks(A, B, C), blocks(D, E, F), blocks(G, H, I).
blocks([], [], []).
blocks([A, B, C|As], [D, E, F|Bs], [G, H, I|Cs]) :-
    all_distinct([A, B, C, D, E, F, G, H, I]), blocks(As, Bs, Cs).

problem([[_,_,_,2,6,_,7,_,1], [6,8,_,_,7,_,_,9,_], [1,9,_,_,_,4,5,_,_],
         [8,2,_,1,_,_,_,4,_], [_,_,4,6,_,2,9,_,_], [_,5,_,_,_,3,_,2,8],
         [_,_,9,3,_,_,_,7,4], [_,4,_,_,5,_,_,3,6], [7,_,3,_,1,8,_,_,_]]).

%% ---- the best of what fits ---------------------------------------------------------------------
%% how many of each thing: weights 3, 4, 7 and 8, values 4, 5, 10 and 11, a sack that holds 25
sack([A, B, C, D], Value) :-
    [A, B, C, D] ins 0..8, 3*A + 4*B + 7*C + 8*D #=< 25, Value #= 4*A + 5*B + 10*C + 11*D,
    once(labeling([max(Value)], [A, B, C, D])).

%% ---- three jobs on one machine -------------------------------------------------------------------
%% lengths 3, 2 and 2; the second after the first; all done as early as can be
jobs(Starts, End) :-
    Starts = [S1, S2, S3], Starts ins 0..20,
    cumulative([task(S1, 3, E1, 1, a), task(S2, 2, E2, 1, b), task(S3, 2, E3, 1, c)], [limit(1)]),
    S2 #>= E1, End #= max(E1, max(E2, E3)), once(labeling([min(End)], [End|Starts])).

main :-
    format("-- an equation, whichever side is known~n"),
    7 #= X1+4, must('7 #= X+4', X1, 3),
    X2*X2 #= 144, X2 #> 0, must('X*X #= 144', X2, 12),
    fact(6, F3), must('6 factorial', F3, 720),
    fact(N3, 720), must('  and whose factorial 720 is', N3, 6),

    format("-- what is known before any search~n"),
    X4 in 1..9, X4 #> 2, X4 #\= 5, fd_dom(X4, D4), must('a domain with a hole', D4, 3..4\/6..9),
    X5 #= 2*Y5, Y5 in 1..4, fd_inf(X5, L5), fd_sup(X5, U5), must('twice 1..4', L5-U5, 2-8),
    send(P6), P6 = ([S6, E6, _, _] + [M6, O6|_] = _), fd_dom(E6, D6),
    must('SEND+MORE=MONEY: three letters found', [S6, M6, O6], [9, 1, 0]), must('  and what E can be', D6, 4..7),
    term_variables(P6, V6), label(V6), must('  the search does the rest', P6, ([9,5,6,7] + [1,0,8,5] = [1,0,6,5,2])),

    format("-- puzzles~n"),
    findall(Q, queens(6, Q), Q7), must('six queens, all four ways', Q7, [[2,4,6,1,3,5], [3,6,2,5,1,4], [4,1,5,2,6,3], [5,3,1,6,4,2]]),
    queens(20, Q8), length(Q8, N8), must('twenty queens', N8, 20),
    problem(R9), sudoku(R9), R9 = [First, _, _, _, _, _, _, _, Last],
    must('a sudoku, with no search at all', First-Last, [4,3,5,2,6,9,7,8,1]-[7,6,3,4,1,8,2,5,9]),

    format("-- a constraint as a number~n"),
    length(L10, 4), L10 ins 0..9, L10 = [3, 7|_], maplist(big, L10, B10), sum(B10, #=, 3), once(label(L10)),
    must('three of four above 5: the first that is so', L10, [3, 7, 6, 6]),

    format("-- the best~n"),
    sack(A11, V11), must('a sack that holds 25', V11-A11, 35-[0, 1, 3, 0]),
    jobs(S12, E12), must('three jobs, done at', E12-S12, 7-[0, 3, 5]),

    format("-- 64 bits~n"),
    Top = 9223372036854775807,
    catch(( X13 #= Top+1, A13 = X13 ), error(E13, _), A13 = E13), must('past them: an error, and no wrong answer', A13, evaluation_error(int_overflow)),
    format("done~n").

big(X, B) :- B #<==> (X #> 5).

%% ----
%% `must/3' is in every lesson, whole, so that a file can be copied
%% anywhere and still run: a tutorial that needs a library beside it is a
%% tutorial that stops working the moment it is moved.
%% `must/3' IS WHY THESE FILES ARE TESTS. Every claim a lesson makes is a
%% goal that has to hold: get it wrong and `main' FAILS, loudly, naming
%% both answers.
must(Label, Got, Want) :-
    (   Got == Want
    ->  format("   ~w = ~q~n", [Label, Got])
    ;   format("   ~w = ~q  BUT THIS LESSON SAYS ~q~n", [Label, Got, Want]),
        fail
    ).

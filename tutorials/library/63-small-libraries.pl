%% LIBRARY 63 -- option, gensym, debug and strings; a text as a stream; flags of your own
%%
%%     ./cocolog run tutorials/library/63-small-libraries.pl main
%%
%% swipl's SMALL LIBRARIES, the ones that ported programs call without a word about it.
%% None needs an import: the first call of option/2, gensym/2, debug/3 or string_lines/2
%% loads its library, as swipl's autoloader does. In a program with green tasks write the
%% import, since no library is loaded by a first call while a world runs.
%%
%%   option        option/2,3 reads one option of a list, select_option/3,4 takes it out,
%%                 merge_options/3 lays new ones over old. Name(Value) and Name = Value
%%                 are the same option.
%%   gensym        a new atom of a base each time: node1, node2, ...
%%   debug         messages of a TOPIC, silent until somebody turns the topic on; and
%%                 assertion/1, a condition that stops the program when it is false.
%%   strings       a text's lines, and the text of lines; indentation off and on; a
%%                 template of {Names}.
%%
%% and three that the system has built in: open_string/2 reads a text as a stream,
%% read_string/3,5 reads so many characters, or up to a separator, and
%% create_prolog_flag/3 makes a flag of the program's own.

:- use_module(library(debug)).
:- set_prolog_flag(double_quotes, string).
:- dynamic heard/1.

%% ---- option/3: every argument that has a usual value --------------------
greeting(Name, Text, Options) :-
    option(word(Word), Options, hello),
    option(marks(N), Options, 1),
    findall('!', between(1, N, _), Ms),
    atomic_list_concat([Word, ', ', Name|Ms], Text).

%% ---- debug/3: a line where the program is, for whoever wants it ---------
total([], 0).
total([X|Xs], T) :-
    total(Xs, T0),
    T is T0 + X,
    debug(total, "~w and ~w is ~w", [T0, X, T]).

%% a program's own way of showing a debug message, for the topics it takes
:- multifile prolog:debug_print_hook/3.
prolog:debug_print_hook(total, Format, Args) :-
    format(atom(A), Format, Args), assertz(heard(A)).

%% ---- open_string/2 and read_string/5: a text read as a file is ----------
fields(Line, Fields) :-
    open_string(Line, S),
    fields_(S, Fields),
    close(S).
fields_(S, [F|Fs]) :-
    read_string(S, ",", " ", Sep, F),
    ( Sep == -1 -> Fs = [] ; fields_(S, Fs) ).

main :-
    format("~n-- option lists~n"),
    greeting(ada, T1, []), must('no option given', T1, 'hello, ada!'),
    greeting(ada, T2, [marks(3), word = hej]), must('two, one as Name = Value', T2, 'hej, ada!!!'),
    select_option(marks(M), [word(hi), marks(2)], Rest),
    must('one taken out', M-Rest, 2-[word(hi)]),
    merge_options([marks(5)], [word(hi), marks(2)], Merged),
    must('new ones over old', Merged, [marks(5), word(hi)]),

    format("~n-- a new name each time~n"),
    gensym(node, N1), gensym(node, N2), gensym(edge, E1),
    must('a count for each base', [N1, N2, E1], [node1, node2, edge1]),
    reset_gensym(node), gensym(node, N3), must('and from 1 again', N3, node1),

    format("~n-- a topic is silent until it is turned on~n"),
    total([1, 2, 3], S1), findall(H, heard(H), Hs1), must('off: the sum and no word', S1-Hs1, 6-[]),
    debug(total), total([1, 2], S2), findall(H, heard(H), Hs2),
    must('on: each step', S2-Hs2, 3-['0 and 2 is 2', '2 and 1 is 3']),
    nodebug(total), findall(B, debugging(total, B), Bs), must('off again, and known', Bs, [false]),

    format("~n-- a condition that must hold~n"),
    assertion(length([a, b], 2)),
    assertion(member(X, [1, 2])), ( var(X) -> Left = nothing ; Left = X ), must('it binds nothing', Left, nothing),
    catch(assertion(S1 =:= 7), error(assertion_error(Why, _), _), true),
    must('a false one is an error', Why, fail),

    format("~n-- lines~n"),
    string_lines("one\ntwo\n", Ls), must('of a text', Ls, ["one", "two"]),
    string_lines(Text, ["one", "two"]), must('and back', Text, "one\ntwo\n"),
    dedent_lines("    if x:\n        y\n", D, []), must('the shared indentation off', D, "if x:\n    y\n"),
    indent_lines("> ", "a\n\nb\n", I), must('a mark before each line that is not blank', I, "> a\n\n> b\n"),
    interpolate_string("{Who} is {Age,unknown}", P, ['Who' = ada], []), must('a template', P, "ada is unknown"),

    format("~n-- a text as a stream~n"),
    fields("a, b b ,c", Fs), must('to a comma, the blanks off', Fs, ["a", "b b", "c"]),
    open_string("p(1). % one\nq(X, Y).", S), read_term(S, T, [comments(Cs)]), read_term(S, U, [variable_names(Vs)]), close(S),
    must('terms read from it', T, p(1)), length(Vs, NV), must('and their variables', NV, 2),
    functor(U, Q, _), must('the second', Q, q), length(Cs, NC), must('a comment after a term is the next one''s', NC, 0),
    open_string("hello world", S3), read_string(S3, 5, H5), read_string(S3, Len, H6), close(S3),
    must('five characters, and the rest', H5-Len-H6, "hello"-6-" world"),

    format("~n-- a flag of the program's own~n"),
    create_prolog_flag(retries, 3, [type(integer)]), current_prolog_flag(retries, R), must('made', R, 3),
    set_prolog_flag(retries, 5), current_prolog_flag(retries, R2), must('set', R2, 5),
    catch(set_prolog_flag(retries, many), error(Err, _), true), must('held to its type', Err, type_error(integer, many)),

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

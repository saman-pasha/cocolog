%% cocolog -- library(debug): messages of a topic, turned on by its name, and assertion/1.
%%
%%     debug(+Topic, +Format, :Args)     format's text on user_error, `% ' before it, while the
%%                                       topic is on; nothing while it is off
%%     debug(+Topic), nodebug(+Topic)    on, off. A topic is any term: bar(_) is every bar
%%     debug(+Topic > +Stream)           on, and to that stream, or a file's name, as well
%%     debugging(?Topic), debugging(?Topic, ?Bool)
%%     list_debug_topics, list_debug_topics(+Options)     active(B), output(S), search(Text)
%%     assertion(:Goal)                  Goal is proved and its bindings undone. One that fails or
%%                                       raises says so and raises assertion_error(Why, Goal)
%%     prolog:debug_print_hook(+Topic, +Format, +Args)    a program's own: it holds, no more is said
%%     prolog:assertion_failed(+Why, :Goal)               ... of an assertion that failed
%%
%% swipl 9.0.4's library(debug) (4.10.0), its texts and its order. What is not swipl's:
%% the topics are the program's own and never a knowledge base's -- they are kept in a
%% global of the store and not in facts, so a library(thread) thread has topics of its own
%% and a green task its host's -- and an assertion that failed prints no backtrace: the
%% error's own has it, where nothing catches it.
%%
%% With the library loaded first, a topic that a debug/3 of the file names is known as the file
%% is read; any other that is turned on is asked about (`no matching debug topic (yet)').
%%
%%     tutorials/library/63-small-libraries.pl
/*  Part of SWI-Prolog

    Author:        Jan Wielemaker
    E-mail:        J.Wielemaker@vu.nl
    WWW:           http://www.swi-prolog.org
    Copyright (c)  2002-2023, University of Amsterdam
                              VU University Amsterdam
                              CWI, Amsterdam
                              SWI-Prolog Solutions b.v.
    All rights reserved.

    Redistribution and use in source and binary forms, with or without
    modification, are permitted provided that the following conditions
    are met:

    1. Redistributions of source code must retain the above copyright
       notice, this list of conditions and the following disclaimer.

    2. Redistributions in binary form must reproduce the above copyright
       notice, this list of conditions and the following disclaimer in
       the documentation and/or other materials provided with the
       distribution.

    THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
    "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
    LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS
    FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE
    COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT,
    INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
    BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
    LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
    CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
    LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN
    ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
    POSSIBILITY OF SUCH DAMAGE.
*/
:- module(prolog_debug,
          [ debug/3, debug/1, nodebug/1, debugging/1, debugging/2,
            list_debug_topics/0, list_debug_topics/1, assertion/1 ]).

:- set_prolog_flag(generate_debug_info, false).

:- meta_predicate assertion(0).
:- multifile prolog:debug_print_hook/3, prolog:assertion_failed/2.
:- dynamic prolog:debug_print_hook/3, prolog:assertion_failed/2.

%% ---- the topics: d(Topic, Enabled, To), the latest changed last ----------
debug_topics_(Ts) :- ( nb_current('$debug_topics', Ts) -> true ; Ts = [] ).

debugging(Topic) :- debugging(Topic, true).
debugging(Topic, Bool) :- debug_topics_(Ts), member(d(Topic, Bool, _), Ts).

debug(Topic) :- debug_set_(Topic, true).
nodebug(Topic) :- debug_set_(Topic, false).

debug_set_(Spec, Val) :-
    (   nonvar(Spec), Spec = (Topic > Out) -> true ; Topic = Spec, Out = (-) ),
    debug_topics_(Ts0),
    debug_changed_(Ts0, Topic, Val, Out, Kept, Changed),
    (   Changed == []
    ->  (   prolog_load_context(file, _) -> true
        ;   print_message(warning, debug_no_topic(Topic))
        ),
        debug_update_(false, [], Val, Out, Enabled, To),
        New = [d(Topic, Enabled, To)]
    ;   New = Changed
    ),
    append(Kept, New, Ts),
    nb_setval('$debug_topics', Ts).

debug_changed_([], _, _, _, [], []).
debug_changed_([d(T0, E0, To0)|Ts], Topic, Val, Out, Kept, Changed) :-
    copy_term(T0-Topic, T1-Topic1),
    (   T1 = Topic1
    ->  debug_update_(E0, To0, Val, Out, E, To),
        Kept = Kept1, Changed = [d(T1, E, To)|Changed1]
    ;   Kept = [d(T0, E0, To0)|Kept1], Changed = Changed1
    ),
    debug_changed_(Ts, Topic, Val, Out, Kept1, Changed1).

debug_update_(_, To0, true, -, true, To) :- !, ( To0 == [] -> To = [user_error] ; To = To0 ).
debug_update_(true, To0, true, Out, true, Output) :- !, ( memberchk(Out, To0) -> Output = To0 ; append(To0, [Out], Output) ).
debug_update_(false, _, true, Out, true, [Out]) :- !.
debug_update_(_, _, false, -, false, []) :- !.
debug_update_(true, [Out], false, Out, false, []) :- !.
debug_update_(true, To0, false, Out, true, Output) :- !, delete(To0, Out, Output).
debug_update_(false, _, false, _, false, []).

debug_topic_(Topic) :-
    debug_topics_(Ts),
    (   member(d(T, _, _), Ts), T =@= Topic -> true
    ;   append(Ts, [d(Topic, false, [])], Ts1), nb_setval('$debug_topics', Ts1)
    ).

%% ---- the messages ---------------------------------------------------------
debug(Topic, Format, Args) :-
    debug_topics_(Ts),
    (   member(d(Topic, true, To), Ts) -> debug_print_(Topic, To, Format, Args) ; true ).

%% a message that a hook or a stream prints on its way is not printed again
debug_print_(_, _, _, _) :- nb_current('$debug_printing', true), !.
debug_print_(Topic, To, Format, Args) :-
    setup_call_cleanup(nb_setval('$debug_printing', true),
                       debug_print_guarded_(Topic, To, Format, Args),
                       nb_setval('$debug_printing', false)).

debug_print_guarded_(Topic, _, Format, Args) :- prolog:debug_print_hook(Topic, Format, Args), !.
debug_print_guarded_(Topic, To, Format, Args) :-
    forall(member(T, To),
           (   debug_output_(T, S, Close),
               print_message_lines(S, kind(debug(Topic)), [Format-Args]),
               ( Close == true -> close(S) ; true )
           )).

debug_output_(user, user_error, false) :- !.
debug_output_(S, S, false) :- memberchk(S, [user_error, user_output]), !.
debug_output_(S, S, false) :- is_stream(S), !.
debug_output_(File, S, true) :- open(File, append, S).

list_debug_topics :- list_debug_topics([]).
list_debug_topics(Text) :- ( atom(Text), Text \== [] ; string(Text) ), !, list_debug_topics([search(Text)]).
list_debug_topics(Options) :-
    print_message(information, debug_topics(header)),
    option(active(Value), Options, _),
    debug_topics_(Ts),
    forall(( member(d(T, Value, To), Ts),
             ( option(output(S), Options) -> memberchk(S, To) ; true ),
             debug_said_(T, Text),
             ( option(search(Search), Options) -> debug_holds_(Text, Search) ; true ) ),
           print_message(information, debug_topic(T, Text, Value, To))).

debug_said_(Topic, Text) :-
    copy_term(Topic, T), numbervars(T, 0, _, [singletons(true)]),
    format(string(Text), '~W', [T, [quoted(true), numbervars(true)]]).
debug_holds_(Text, Search) :-
    string_lower(Text, T), string_lower(Search, S), sub_string(T, _, _, _, S), !.

%% ---- assertion/1 ----------------------------------------------------------
assertion(G) :- \+ \+ catch(G, Error, debug_assertion_failed_(Error, G)), !.
assertion(G) :- debug_assertion_failed_(fail, G).

debug_assertion_failed_(Why, G) :- prolog:assertion_failed(Why, G), !.
debug_assertion_failed_(Why, _) :- debug_rethrown_(Why), !, throw(Why).
debug_assertion_failed_(Why, G) :-
    print_message(error, assertion_failed(Why, G)),
    throw(error(assertion_error(Why, G), _)).

debug_rethrown_(Why) :- Why == time_limit_exceeded.
debug_rethrown_(Why) :- Why == '$aborted'.

%% ---- what a file that names a topic says of it ----------------------------
:- multifile system:goal_expansion/2.
:- dynamic system:goal_expansion/2.
system:goal_expansion(debug(Topic, _, _), _) :- debug_topic_(Topic), fail.
system:goal_expansion(debugging(Topic), _) :- debug_topic_(Topic), fail.

:- multifile prolog:message//1.
prolog:message(assertion_failed(_, G)) --> [ 'Assertion failed: ~q'-[G] ].
prolog:message(debug(Fmt, Args)) --> [ Fmt-Args ].
prolog:message(debug_no_topic(Topic)) --> [ '~q: no matching debug topic (yet)'-[Topic] ].
prolog:message(debug_topics(header)) --> [ '~w~t ~w~35| ~w'-['Debug Topic', 'Activated', 'To'] ].
prolog:message(debug_topic(_, Text, true, [user_error])) --> !, [ '~s~t yes~35|'-[Text] ].
prolog:message(debug_topic(_, Text, true, To)) --> [ '~s~t yes~35| ~q'-[Text, To] ].
prolog:message(debug_topic(_, Text, false, _)) --> [ '~s~t -~35|'-[Text] ].

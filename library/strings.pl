%% cocolog -- library(strings): text a line at a time, and a template of {Names}.
%%
%%     string_lines(?String, ?Lines)              the lines of a text, or the text of lines
%%     dedent_lines(+In, -Out, +Options)          the indentation every line shares, taken off;
%%                                                tab(W), chars(Chars)
%%     indent_lines(+Prefix, +In, -Out)           Prefix before each line that is not blank
%%     indent_lines(:Pred, +Prefix, +In, -Out)    ... each line Pred holds of
%%     interpolate_string(:In, -Out, +Map, +Options)   {Name}, {Name,Default}, and with
%%                                                goals(true) {@Goal}, Map a list of Name=Value
%%
%% swipl 9.0.4's library(strings) without its quasi quotation, {|string||...|}, which the
%% reader has not got (4.10.0): string/4 is not here. The clauses are swipl's, and so is
%% the notice below.
%%
%%     tutorials/library/63-small-libraries.pl
/*  Part of SWI-Prolog

    Author:        Jan Wielemaker
    E-mail:        jan@swi-prolog.org
    WWW:           http://www.swi-prolog.org
    Copyright (c)  2020, SWI-Prolog Solutions b.v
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
:- module(strings,
          [ dedent_lines/3, indent_lines/3, indent_lines/4, interpolate_string/4, string_lines/2 ]).

:- set_prolog_flag(generate_debug_info, false).
:- set_prolog_flag(double_quotes, string).

:- meta_predicate
    interpolate_string(:, -, +, +),
    indent_lines(1, +, +, -).

interpolate_string(Module:In, Out, Map, Options) :-
    comp_interpolate(In, Compiled, Map, [module(Module)|Options]),
    exec_interpolate(Compiled, Out, Map).

comp_interpolate(In, Compiled, Map, Options) :-
    string_codes(In, Codes),
    phrase(interpolate(Compiled, [], Map, Options), Codes).

interpolate([PreS,Action|T0], T, Map, Options) -->
    string(Pre),
    "{", interpolate_pattern(Action, Options), "}",
    !,
    { string_codes(PreS, Pre) },
    interpolate(T0, T, Map, Options).
interpolate(T0, T, _Map, _Options) -->
    string(Pre),
    eos,
    (   { Pre == [] }
    ->  { T0 = T }
    ;   { string_codes(PreS, Pre),
          T0 = [PreS|T]
        }
    ).

interpolate_pattern(Pattern, _) -->
    prolog_var_name(Name),
    !,
    (   ","
    ->  default_value(Default),
        { Pattern = var(Name, Default) }
    ;   { Pattern = var(Name) }
    ).
interpolate_pattern(goal(Goal), Options) -->
    { option(goals(true), Options, false) },
    "@",
    !,
    goal(Goal, Options).

default_value(String) -->
    string_without("}", Codes),
    { string_codes(String, Codes) }.

goal(M:Goal, Options) -->
    string_without("}", Codes),
    { option(module(M), Options, user),
      string_codes(String, Codes),
      term_string(Goal, String)
    }.

exec_interpolate(Compiled, String, Map) :-
    maplist(exec_interpolate1(Map), Compiled, Parts),
    atomics_to_string(Parts, String).

exec_interpolate1(Map, var(Var), Out) :-
    !,
    (   memberchk(Var = Value, Map)
    ->  format(string(Out), '~w', Value)
    ;   existence_error(template_var, Var)
    ).
exec_interpolate1(Map, var(Var, Default), Out) :-
    !,
    (   memberchk(Var = Value, Map)
    ->  true
    ;   Value = Default
    ),
    format(string(Out), '~w', Value).
exec_interpolate1(_Map, goal(Goal), Out) :-
    !,
    format(string(Out), '~@', [Goal]).
exec_interpolate1(_, String, String).

string_lines(String, Lines) :-
    (   var(String)
    ->  must_be(list, Lines),
        append(Lines, [""], Lines1),
        atomics_to_string(Lines1, "\n", String)
    ;   split_string(String, "\n", "", Lines0),
        (   append(Lines, [""], Lines0)
        ->  true
        ;   Lines = Lines0
        )
    ).

dedent_lines(In, Out, Options) :-
    option(tab(Tab), Options, 0),
    option(chars(Chars), Options, "\s\t"),
    string_codes(Sep, Chars),
    How = s(Tab,Sep),
    split_string(In, "\n", "", Lines),
    foldl(common_indent(How), Lines, _, Indent0),
    (   prepare_delete(Indent0, Indent)
    ->  maplist(dedent_line(Tab, Indent), Lines, Dedented),
        atomics_to_string(Dedented, "\n", Out)
    ;   length(Lines, NLines),
        NewLines is NLines - 1,
        length(Codes, NewLines),
        maplist(=(0'\n), Codes),
        string_codes(Out, Codes)
    ).

prepare_delete(Var, _) :-               % All blank lines
    var(Var),
    !,
    fail.
prepare_delete(Width, Width) :-
    integer(Width),
    !.
prepare_delete(Codes, String) :-
    string_codes(String, Codes).

common_indent(s(0,Sep), Line, Indent0, Indent) :-
    !,
    line_indent(Line, Indent1, Sep),
    join_indent(Indent0, Indent1, Indent).
common_indent(s(Tab,Sep), Line, Indent0, Indent) :-
    !,
    line_indent_width(Line, Indent1, Tab, Sep),
    join_indent_width(Indent0, Indent1, Indent).

line_indent(Line, Indent, Sep) :-
    string_codes(Line, Codes),
    code_indent(Codes, Indent0, Sep),
    (   is_list(Indent0)
    ->  Indent = Indent0
    ;   true
    ).

code_indent([H|T0], [H|T], Sep) :-
    string_code(_, Sep, H),
    !,
    code_indent(T0, T, Sep).
code_indent([], _, _) :-
    !.
code_indent(_, [], _).

join_indent(Var, Indent, Indent) :-
    var(Var),
    !.
join_indent(Indent, Var, Indent) :-
    var(Var),
    !.
join_indent(Indent1, Indent2, Indent) :-
    shared_prefix(Indent1, Indent2, Indent).

shared_prefix(Var, Prefix, Prefix) :-
    var(Var),
    !.
shared_prefix(Prefix, Var, Prefix) :-
    var(Var),
    !.
shared_prefix([H|T0], [H|T1], [H|T]) :-
    !,
    shared_prefix(T0, T1, T).
shared_prefix(_, _, []).

line_indent_width(Line, Indent, Tab, Sep) :-
    string_codes(Line, Codes),
    code_indent_width(Codes, 0, Indent, Tab, Sep).

code_indent_width([H|T], Indent0, Indent, Tab, Sep) :-
    string_code(_, Sep, H),
    !,
    update_pos(H, Indent0, Indent1, Tab),
    code_indent_width(T, Indent1, Indent, Tab, Sep).
code_indent_width([], _, _, _, _) :-
    !.
code_indent_width(_, Indent, Indent, _, _).

join_indent_width(Var, Indent, Indent) :-
    var(Var),
    !.
join_indent_width(Indent, Var, Indent) :-
    var(Var),
    !.
join_indent_width(Indent0, Indent1, Indent) :-
    Indent is min(Indent0, Indent1).

dedent_line(_Tab, Indent, String, Dedented) :-
    string(Indent),
    !,
    (   string_concat(Indent, Dedented, String)
    ->  true
    ;   Dedented = ""               % or ""?
    ).
dedent_line(Tab, Indent, String, Dedented) :-
    string_codes(String, Codes),
    delete_width(0, Indent, Codes, Codes1, Tab),
    string_codes(Dedented, Codes1).

delete_width(Here, Indent, Codes, Codes, _) :-
    Here =:= Indent,
    !.
delete_width(Here, Indent, Codes0, Codes, _) :-
    Here > Indent,
    !,
    NSpaces is Here-Indent,
    length(Spaces, NSpaces),
    maplist(=(0'\s), Spaces),
    append(Spaces, Codes0, Codes).
delete_width(Here, Indent, [H|T0], T, Tab) :-
    !,
    update_pos(H, Here, Here1, Tab),
    delete_width(Here1, Indent, T0, T, Tab).
delete_width(_, _, [], [], _).

update_pos(0'\t, Here0, Here, Tab) :-
    !,
    Here is ((Here0+Tab)//Tab)*Tab.
update_pos(_, Here0, Here, _) :-
    Here is Here0 + 1.

indent_lines(Prefix, In, Out) :-
    indent_lines(ignore_whitespace_line, Prefix, In, Out).

indent_lines(Pred, Prefix, In, Out) :-
    % Use split_string/4 rather than string_lines/2, to preserve final "\n".
    split_string(In, "\n", "", Lines0),
    (   append(Lines, [""], Lines0)
    ->  maplist(concat_to_string(Pred, Prefix), Lines, IndentedLines0),
        append(IndentedLines0, [""], IndentedLines),
        atomics_to_string(IndentedLines, "\n", Out)
    ;   Lines = Lines0,
        maplist(concat_to_string(Pred, Prefix), Lines, IndentedLines),
        atomics_to_string(IndentedLines, "\n", Out)
    ).

ignore_whitespace_line(Str) :-
    \+ split_string(Str, "", " \t", [""]).

:- meta_predicate concat_to_string(:, +, +, -).

concat_to_string(Pred, Prefix, Line, Out) :-
    (   call(Pred, Line)
    ->  atomics_to_string([Prefix, Line], Out)
    ;   Out = Line
    ).

%  library(option), library(gensym), library(strings) and library(debug), swipl
%  9.0.4's (cocolog 4.10.0). option is swipl's own file, brought by the first call of
%  one of its names; the other three are cocolog's files of swipl's clauses. The case
%  holds:
%  - option/2,3, select_option/3,4, merge_options/3 and meta_options/3: Name(Value)
%    and Name = Value, the first that is there, a default, what is no list;
%  - gensym/2, reset_gensym/0,1: a count a base, of any atomic;
%  - string_lines/2 both ways, dedent_lines/3, indent_lines/3,4, interpolate_string/4;
%  - debug/1,3, nodebug/1, debugging/1,2: a topic that is a term, a stream for it, the
%    hook, a topic nobody named and one the file names, a message of several lines;
%    assertion/1: its goal's bindings undone, what it says and what it raises, its hook;
%  - library(error)'s raisers, and how many frames deep each is; a type's test.
%  Run by BOTH SWI-Prolog and cocolog, output compared byte for byte. Not here: the
%  quasi quotation of library(strings), dicts as options, and what assertion/1 prints on
%  user_error, a backtrace in swipl (COMPAT.md).
:- use_module(library(debug)).
:- set_prolog_flag(double_quotes, string).
:- style_check(-singleton).
:- multifile prolog:debug_print_hook/3, prolog:assertion_failed/2.
:- dynamic prolog:debug_print_hook/3, prolog:assertion_failed/2, hooked/0.

pv(T) :- \+ \+ ( term_variables(T, Vs), pb(Vs, 0), print(T) ).
pb([], _).
pb(['$VAR'(N)|Vs], N) :- N1 is N + 1, pb(Vs, N1).
t(L, G) :- catch(( G -> R = yes(G) ; R = no ), E, R = caught(E)),
    ( R = caught(error(F, C)) -> pv(L-caught(F, C)) ; pv(L-R) ), nl.

is_meta(goal).
%% the topics that a file's debug/3 names are known when it is read, and are off
named(X) :- debug(known, "known", []), debug(bar(X), "bar", []), debug(hook(X), "hook", []).
prolog:debug_print_hook(hook(X), F, As) :- hooked, format("[~w] ", [X]), format(F, As), nl.
prolog:assertion_failed(W, G) :- hooked, pv(hooked(W, G)), nl, throw(mine).

main :- options, symbols, lines, topics, assertions, raisers.

options :-
    t(a1, option(a(X1), [b(1), a(2), a(3)])), t(a2, option(a(X2), [a=2, a(3)])), t(a3, option(a(X3), [b(1)])), t(a4, option(a(X4), [b(1)], 7)), t(a5, option(a(X5), [a(1)], 7)),
    t(a6, option(a(2), [a(1), a(2)])), t(a7, option(a(X7), foo)), t(a8, option(a(X8), _)), t(a9, option(a(X9, Y9), [a(1), a(2, 3)])), t(b1, option(a, [b, a])),
    t(b2, select_option(a(Y2), [b(1), a(2), a(3)], R2)), t(b3, select_option(a(Y3), [b(1), a=2], R3)), t(b4, select_option(a(Y4), [b(1)], R4)), t(b5, select_option(a(Y5), [b(1)], R5, 9)), t(b6, select_option(a(Y6), [a(1), b(1)], R6, 9)),
    t(c1, merge_options([a(1), c=3], [b(2), a(0)], M1)), t(c2, merge_options([], [b=2, a(0)], M2)), t(c3, merge_options([z(1), a(1)], [], M3)), t(c4, merge_options([a(1), a(1, 2)], [a(3), b-4, a=5], M4)),
    t(d1, meta_options(is_meta, user:[goal(foo), x(foo), goal=bar, goal(m:baz)], O1)), t(d2, meta_options(is_meta, [goal(foo)], O2)), t(d3, meta_options(is_meta, user:foo, O3)), t(d4, option(a(_), [_])).

symbols :-
    t(e1, ( gensym(a, X1), gensym(a, X2), gensym(b, X3) )), t(e2, ( reset_gensym(a), gensym(a, Y1), gensym(b, Y2) )), t(e3, ( reset_gensym, gensym(a, Z1), gensym(b, Z2) )),
    t(e4, gensym(_, _)), t(e5, gensym(12, _)), t(e6, gensym("s", _)), t(e7, gensym(f(x), _)), t(e8, reset_gensym(_)), t(e9, reset_gensym(nosuch)).

lines :-
    t(f1, string_lines("a\nb\n", L1)), t(f2, string_lines("a\nb", L2)), t(f3, string_lines("", L3)), t(f4, string_lines("\n", L4)), t(f5, string_lines(S5, [a, "b", 12])), t(f6, string_lines(S6, [])), t(f7, string_lines(_, _)),
    t(f8, string_lines(abc, ["abc"])), t(f9, string_lines(f(x), _)), t(g1, string_lines("a\r\nb", L10)), t(g2, string_lines('x\ny', L11)),
    t(h1, dedent_lines("  a\n    b\n  c", D1, [])), t(h2, dedent_lines("\ta\n    b\n", D2, [tab(4)])), t(h3, dedent_lines("a\n\n  b", D3, [])), t(h4, dedent_lines("\n    a\n\n      b\n", D4, [])), t(h5, dedent_lines("\n\n", D5, [])),
    t(h6, dedent_lines("| a\n| b", D6, [chars("| ")])),
    t(i1, indent_lines("  ", "a\nb\n\nc", I1)), t(i2, indent_lines([L]>>( L \== "" ), ">", "a\n\nb", I2)), t(i3, indent_lines("", "a\n b\n", I3)), t(i4, indent_lines("# ", " \nx", I4)),
    t(j1, interpolate_string("hello {Name}, {X}", J1, ['Name'=bob, 'X'=42], [])), t(j2, interpolate_string("hello {Y}", J2, ['X'=42], [])), t(j3, interpolate_string("a {Y,none} {x}", J3, ['X'=42], [])),
    t(j4, interpolate_string("a {@write(b)} c", J4, [], [goals(true)])), t(j5, interpolate_string("a {@write(b)} c", J5, [], [])).

%% what a debug/3 prints goes to user_error: a stream of the program's reads better here
topics :-
    said(k0, debug(known)), said(k1, named(1)), said(k2, ( debug(foo), debug(foo, "p ~w", [1]), debug(bar(1), 'bar ~w', [1]), debug(foo, hello, []) )),
    said(k3, ( debug(bar(_)), debug(bar(2), 'bar ~w', [2]), debug(foo, "a~nb", []), nodebug(foo), debug(foo, no, []) )), said(k4, debug(zork)), said(k5, debug(zork)),
    t(k6, debugging(foo)), t(k7, debugging(zork)), t(k8, debugging(foo, B8)), t(k9, debugging(bar(7))),
    findall(T-B, ( member(T, [foo, bar(_), zork]), debugging(T, B) ), L), pv(l1-L), nl,
    said(l4, debug(zork, "one ~w", x)),
    open('to.txt', write, S), debug(zip > S), debug(zip, "to a stream ~a", [x]), nodebug(zip > S), debug(zip, "none", []), t(l5, debugging(zip)), close(S),
    read_file_to_string('to.txt', Text, []), pv(l6-Text), nl,
    assertz(hooked), debug(hook(_)), t(l7, debug(hook(1), "by the hook ~w", [2])), said(l8, debug(foo, "off", [])), retractall(hooked), said(l9, debug(hook(1), "none ~w", [2])).

said(L, G) :- flush_output, writeln(L), flush_output, G, flush_output.

assertions :-
    t(m1, assertion(true)), t(m2, assertion(member(X2, [1, 2]))), t(m3, ( assertion(member(X3, [1, 2])), var(X3) )),
    assertz(hooked), t(m4, assertion(fail)), t(m5, assertion(atom_length(_, _))), t(m6, assertion(throw(x))), retractall(hooked), t(m7, assertion(throw(time_limit_exceeded))).

raisers :-
    t(n1, existence_error(a, b)), t(n2, existence_error(a, b, [c])), t(n3, permission_error(a, b, c(_))), t(n4, representation_error(x)), t(n5, resource_error(x)),
    t(n6, syntax_error(x)), t(n7, uninstantiation_error(x)), t(n8, instantiation_error(x)),
    t(n9, call_with_depth_limit(permission_error(a, b, c), 1, _)), t(o1, call_with_depth_limit(permission_error(a, b, c), 2, _)), t(o2, call_with_depth_limit(syntax_error(a), 1, _)),
    t(o3, once(( current_type(char, V3, B3), B3 = '$is_char'(W3), V3 == W3 ))), t(o4, current_type(no_type, _, _)), t(o5, once(current_type(nonneg, x, ( integer(x), x >= 0 )))).

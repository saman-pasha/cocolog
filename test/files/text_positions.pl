%% subterm_positions(P) of a text's read, held to swipl 9.0.4 (cocolog
%% 3.87.0): read_term_from_atom/3 and term_string/3 bind P to the term's
%% positions in characters from the text's start, read_term/3's shapes --
%% From-To, string_position/2, term_position/5, list_position/4,
%% brace_term_position/3, parentheses_term_position/3 -- and a text of
%% layout alone, `end_of_file', to (N-1)-(N+10), N its characters. Through
%% 3.86.0 P was left unbound. term_position(P) is no option of theirs in
%% swipl, and P stays unbound there.
%%
%% Each line is the text and the positions alone, so the two systems'
%% names of variables and their writes past ASCII never reach the output.

:- set_prolog_flag(double_quotes, codes).

r(A) :-
    catch(( read_term_from_atom(A, _, [subterm_positions(P)]),
            ( var(P) -> W = unbound ; W = P ) ),
          E, W = raised(E)),
    writeq(r(A, W)), nl.

s(S) :-
    catch(( atom_string(A, S),
            term_string(_, A, [subterm_positions(P)]),
            ( var(P) -> W = unbound ; W = P ) ),
          E, W = raised(E)),
    writeq(s(S, W)), nl.

main :-
    forall(member(A, [ 'f(a,b)', '', ' ', '   ', '% c', '/* x */', '  /* x */  ',
                       'a.', 'a. ', '  a  ', 'ab . x', '"ab"', '0''a', '[]', '{}',
                       '- (1)', 'f(- 1)', 'a- - -b', '[a|b]', '[x, "s"|Y] + {z}',
                       'end_of_file', 'a :- (b ; c)', 'g( x )', '- 1', '-1',
                       'f(\n  g(X),\n  [1,2])', '\'q\'(1)', 'X', '_' ]),
           r(A)),
    %% a text past ASCII counts characters, never bytes -- each text made
    %% from its code points, so no reading of this file's encoding is asked
    forall(member(C2, [ [0'\xE9, 0'(, 0'\xFC, 0'), 0'., 0' , 0'b],
                        [0' , 0'\xE9, 0' ],
                        [0'\xE4, 0'+, 0'\xF6],
                        [0'\x3B1, 0'(, 0'\x3B2, 0',, 0'\x4E2D, 0')],
                        [0'", 0'\x3B1, 0'\x3B2, 0'", 0'+, 0'x],
                        [0'\x2200, 0'(, 0'x, 0')],
                        [0'[, 0'\x3B1, 0'|, 0'T, 0']] ]),
           ( atom_codes(A2, C2), atom_length(A2, L2),
             read_term_from_atom(A2, _, [subterm_positions(P2)]),
             writeq(wide(L2, P2)), nl )),
    %% the option written Name = V, said twice (the last), beside
    %% variable_names, and term_position, which is none of theirs
    read_term_from_atom(foo, _, [subterm_positions = P3]), writeq(eq(P3)), nl,
    read_term_from_atom('f(X)', _, [subterm_positions(_), variable_names(V4),
                                    subterm_positions(P4)]),
    length(V4, N4), writeq(twice(P4, N4)), nl,
    read_term_from_atom(foo, _, [term_position(P5)]),
    ( var(P5) -> writeln(tp_unbound) ; writeq(tp(P5)), nl ),
    %% a position that does not unify fails the read
    ( read_term_from_atom(foo, _, [subterm_positions(1-2)]) -> writeln(yes) ; writeln(no) ),
    forall(member(S, ["f(a,b)", "", "  ", "a+b*c"]), s(S)).


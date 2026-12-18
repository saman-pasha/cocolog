%  An unknown procedure's near names past ASCII (cocolog 3.87.1), held to
%  swipl 9.0.4. Run by BOTH SWI-Prolog and cocolog, output compared byte
%  for byte.
%
%  swipl's dwimMatch (pl-dwim.c) compares the bytes stringAtom() hands it:
%  an atom whose characters are all at most U+00FF is its Latin-1, a byte
%  a character, so `cafe' is one character off `caf<E9>'; any other atom is
%  wide, its pl_wchar_t array read as a C string -- the first character's
%  bytes, least first, up to the first zero -- so <3B1><3B2> is the bytes
%  B1 03, as <3B1><3B2><3B3> and <3B1>xyzw are, and the three are one name
%  to it. A byte's class is its row of _PL_char_types: Latin-1's letters
%  are small or capital, and so begin a sub-word. Through 3.87.0 cocolog
%  compared the UTF-8 bytes.
%
%  The file is ASCII, every name made from its code points and every line
%  printed ASCII, a code past it written <HEX>: swipl reads a file and
%  writes to a terminal in the locale's encoding, and the names it holds
%  are the same in every locale only when made so.

defs([ [0x3B1, 0x3B2, 0x3B3]/0,
       [0x3B1, 0'x, 0'y, 0'z, 0'w]/1,
       [0'c, 0'a, 0'f, 0xE9]/0,
       [0'n, 0'a, 0xEF, 0'v, 0'e, 0'C, 0'a, 0't]/0,
       [0xE9, 0'l, 0'a, 0'n]/0,
       [0xC0, 0'b, 0'c, 0'D, 0'e, 0'f]/0,
       [0'a, 0'b, 0xC9, 0't, 0'a, 0't]/1,
       [0x100, 0'x, 0'y, 0'z]/1
     ]).

goals([ [0x3B1, 0x3B2, 0x3B4]/0,          % wide: B1 03 against B1 03, equal
        [0x3B1, 0x3B2]/0,                 % ...and so is a shorter one
        [0x3B1, 0'x, 0'y, 0'z, 0'q]/1,    % ...and a longer one
        [0'a, 0x3B2, 0'c]/0,              % wide: `a' alone, too short
        [0x100, 0'b, 0'c]/0,              % wide, its first byte zero: empty
        [0'c, 0'a, 0'f, 0xE8]/0,          % Latin-1: one character off
        [0'c, 0'a, 0'f, 0'e]/0,           % ASCII against Latin-1: one off
        [0'c, 0'a, 0't, 0'N, 0'a, 0xEF, 0'v, 0'e]/0, % sub-words swapped
        [0'n, 0'a, 0xEF, 0'v, 0'e, 0'_, 0'c, 0'a, 0't]/0, % separated
        [0xE9, 0'l, 0'a, 0'm]/0,          % one character off
        [0xE0, 0'b, 0'c, 0'_, 0'd, 0'e, 0'f]/0, % <C0> is no <E0>: nothing
        [0xC9, 0't, 0'a, 0't, 0'a, 0'b]/0,      % one sub-word: nothing
        [0xC9, 0't, 0'a, 0't, 0'a, 0'_, 0'a, 0'b]/0, % they differ: nothing
        [0xC9, 0't, 0'a, 0't, 0'_, 0'a, 0'b]/1  % <C9> a capital: swapped
      ]).

main :-
    defs(Ds),
    forall(member(D, Ds), ( head(D, H), assertz(H) )),
    goals(Gs),
    forall(member(G, Gs), ( head(G, H), unknown(H) )).

head(Cs/A, H) :-
    atom_codes(N, Cs),
    length(As, A),
    H =.. [N|As].

unknown(G) :-
    catch(G, E, true),
    (   var(E)
    ->  format("no error~n")
    ;   message_to_codes_ascii(E)
    ).

message_to_codes_ascii(E) :-
    message_to_string(E, S),
    string_codes(S, Cs),
    forall(member(C, Cs), put_ascii(C)),
    nl.

put_ascii(C) :-
    (   C < 128
    ->  format("~c", [C])
    ;   format("<~16r>", [C])
    ).

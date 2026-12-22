%  A program's own definition of a library's name, its file read again
%  (cocolog 4.0.0), held to swipl 9.0.4. Run by BOTH SWI-Prolog and
%  cocolog, output compared byte for byte.
%
%  A file read again that defines the name no more gives it up: the next
%  call reaches the library's, which that call imports -- so a third version
%  that defines it again is refused. A name nothing called is the file's
%  again. The versions are renamed in the file's place (test/files.pl's
%  `ow/2'). A file loaded by a goal of the run that goes on takes its names
%  before the goal after it, and the libraries keep theirs.

show(T, G) :-
    once(findnsols(5, T, G, L)),
    format(user_error, '~q~n', [L]).

ask :-
    show(X-Y, append(X, Y, [k])),
    show(Z, last([1, 2], Z)),
    show(Q, q(Q)).

put(V) :- rename_file(V, 'f.pl'), consult(f).

main :-
    %% a file a goal loads, and the goal after it a library's, which goes on
    %% calling its own select/3
    consult(ld), ( permutation([1, 2], P0) -> true ; P0 = failed ),
    format(user_error, '~q~n', [P0]), show(S0, select(S0, _, _)),
    put('v1.pl'), ask,
    show(M, nextto(M, _, [own])),
    put('v2.pl'), ask,
    put('v3.pl'), ask,
    show(M2, nextto(M2, _, [own])),
    put('v4.pl'), ask,
    show(P, permutation([1, 2], P)).

%% library(stream) -- files as streams: bytes, characters, lines, terms and
%% formatted text, under names of its own and under ISO's, held to what came
%% back.
%%
%% EVERY CHECK WRITES A FILE AND READS IT BACK, in this process, through
%% the module: what `stream_format' put down is what `stream_read_line'
%% picks up, byte for byte, and `read_file_to_codes/2' -- the one file
%% reader the interpreter had before this -- is the second witness where
%% one is wanted. A CLAUSE HAS ONE SCOPE: every check's variables carry
%% its number.
%%
%%     cocolog -s test/stream.pl        from the checkout root
%%
%% SKIPs without library/stream.so -- sh modules/stream/build.sh, which
%% needs nothing but a C compiler.

:- use_module('test/prelude.pl').

main :-
    ( exists_file('library/stream.so') -> true ; skip('(no library/stream.so -- sh modules/stream/build.sh)') ),
    ( catch(use_module(library(stream)), _, fail) -> true ; skip('(library(stream) will not load)') ),
    scratch(D),
    text_out_and_in(D),
    characters(D),
    binary(D),
    octets(D),
    positions(D),
    counters(D),
    encodings(D),
    formatted(D),
    terms(D),
    the_standard_three,
    properties(D),
    what_goes_wrong(D),
    iso_names(D),
    aliases(D),
    current_io(D),
    read_options(D),
    read_positions(D),
    codes(D),
    sinks,
    pushback_refused(D),
    read_refused(D),
    shl(['rm -rf ', D]),
    checks_done.

%% the shape of a ball with its context taken off: check/3 compares with ==
ball(error(error(E, _)), E) :- !.
ball(error(E, _), E) :- !.
ball(error(E), E) :- !.
ball(X, X).

path(D, Name, Path) :- atomic_list_concat([D, '/', Name], Path).

%% A FILE'S BYTES, whatever the program counts: read_file_to_codes/2 answers
%% code points under characters, the default since 2.0.0 (a byte that is no
%% UTF-8 as U+DC00 plus it), and string_bytes/3 gives back exactly the bytes
%% they came from -- under bytes the same list
file_bytes(F, Bytes) :- read_file_to_codes(F, Cs), string_bytes(Cs, Bytes, utf8).

%% root writes through a mode of 444, so a permission check has nothing to
%% see there -- a container runs as root as often as not
running_as_root :-
    catch(( use_module(library(os)), os_uid(0) ), _, fail).

%% ---- text: lines out, lines in ---------------------------------------------

text_out_and_in(D) :-
    section('text: lines out, lines in'),
    path(D, 't.txt', T),
    answer(( stream_open(T, write, S1), stream_write_text(S1, hello), stream_nl(S1),
             stream_write_text(S1, "two words"), stream_nl(S1), stream_write_text(S1, 'no newline at the end'),
             stream_close(S1), read_file_to_codes(T, C1), atom_codes(A1, C1) ), A1, G1),
    check('stream_write_text and stream_nl write what they were given', G1, 'hello\ntwo words\nno newline at the end'),
    answer(( stream_open(T, read, S2), stream_read_line(S2, L2a), stream_read_line(S2, L2b), stream_read_line(S2, L2c),
             stream_read_line(S2, L2d), stream_close(S2),
             atom_codes(A2a, L2a), atom_codes(A2b, L2b), atom_codes(A2c, L2c) ), A2a-A2b-A2c-L2d, G2),
    check('stream_read_line: the newline off, the last line without one still a line, then end_of_file', G2,
          hello-'two words'-'no newline at the end'-end_of_file),
    answer(( stream_open(T, read, S3), stream_read_lines(S3, Ls3), stream_close(S3), length(Ls3, N3) ), N3, G3),
    check('stream_read_lines reads the rest', G3, 3),
    answer(( stream_open(T, append, S4), stream_write_text(S4, "\r\nfourth\r\n"), stream_close(S4),
             stream_open(T, read, S4b), stream_read_lines(S4b, Ls4), stream_close(S4b), last(Ls4, L4), atom_codes(A4, L4) ), A4, G4),
    check('append adds to the end, and a CR before the newline comes off', G4, fourth),
    answer(( stream_open(T, write, S5), stream_close(S5), stream_open(T, read, S5b),
             ( stream_eof(S5b) -> E5 = eof ; E5 = more ), stream_read_all(S5b, All5), stream_close(S5b) ), E5-All5, G5),
    check('write truncates, and an empty file is at its end at once', G5, eof-[]).

%% ---- characters, which are UTF-8 -------------------------------------------

characters(D) :-
    section('characters: one UTF-8 character at a time'),
    path(D, 'c.txt', C),
    answer(( stream_open(C, write, S1), stream_put_char(S1, a), stream_put_char(S1, 'é'), stream_put_char(S1, '€'),
             stream_put_char(S1, '\n'), stream_close(S1), file_bytes(C, Cs1), length(Cs1, N1) ), N1, G1),
    check('put_char writes a character''s bytes: 1 + 2 + 3 + 1', G1, 7),
    answer(( stream_open(C, read, S2), stream_get_char(S2, C2a), stream_get_char(S2, C2b), stream_get_char(S2, C2c),
             stream_get_char(S2, C2d), stream_get_char(S2, C2e), stream_close(S2) ), [C2a, C2b, C2c, C2d, C2e], G2),
    check('get_char answers each character whole, then end_of_file', G2, [a, 'é', '€', '\n', end_of_file]),
    answer(( stream_open(C, read, S3), stream_get_char(S3, _), stream_peek_char(S3, P3), stream_position(S3, Pos3a),
             stream_get_char(S3, C3), stream_position(S3, Pos3b), stream_close(S3) ), P3-Pos3a-C3-Pos3b, G3),
    check('peek_char leaves the character and the position where they were', G3, 'é'-1-'é'-3),
    answer(( stream_open(C, read, S4), stream_peek_char(S4, _), stream_read_line(S4, L4), stream_close(S4), atom_codes(A4, L4) ), A4, G4),
    check('a line read after a peek starts with the peeked character', G4, 'aé€'),
    answer(( stream_open(C, read, S5), stream_get_char(S5, _), stream_seek(S5, 0), stream_get_char(S5, C5), stream_close(S5) ), C5, G5),
    check('seek(0) starts again', G5, a),
    %% a seek moves the file under the counters: the position asked after
    %% one is counted again from the file (st_pos_sync), its characters too
    answer(( stream_open(C, read, S6), stream_seek(S6, 3), stream_property(S6, position(P6)), stream_get_char(S6, C6),
             stream_close(S6) ), P6-C6, G6),
    check('a position after a seek counts the file up to it', G6, '$stream_position'(2, 1, 2, 3)-'€').

%% ---- bytes ---------------------------------------------------------------

binary(D) :-
    section('binary: bytes, and its characters are its bytes'),
    path(D, 'b.bin', B),
    answer(( stream_open(B, write, [type(binary)], S1), stream_write_bytes(S1, [0, 1, 2, 255, 10, 13]), stream_put_byte(S1, 7),
             stream_close(S1), file_bytes(B, Cs1) ), Cs1, G1),
    check('write_bytes and put_byte: every value 0..255, a NUL included', G1, [0, 1, 2, 255, 10, 13, 7]),
    answer(( stream_open(B, read, [type(binary)], S2), stream_get_byte(S2, B2a), stream_peek_byte(S2, B2b), stream_get_byte(S2, B2c),
             stream_read_bytes(S2, 3, Bs2), stream_read_bytes(S2, 10, Bs2b), stream_get_byte(S2, B2e), stream_close(S2) ),
           B2a-B2b-B2c-Bs2-Bs2b-B2e, G2),
    check('get, peek, read N (short at the end), and -1 past it', G2, 0-1-1-[2, 255, 10]-[13, 7]-(-1)),
    answer(( stream_open(B, read, [type(binary)], S3), stream_size(S3, Sz3), stream_read_all(S3, All3), length(All3, N3), stream_close(S3) ), Sz3-N3, G3),
    check('size is the file''s, and read_all reads it whole', G3, 7-7),
    answer(( stream_open(B, update, [type(binary)], S4), stream_seek(S4, 1), stream_put_byte(S4, 99), stream_flush(S4),
             stream_seek(S4, 0), stream_read_bytes(S4, 7, Bs4), stream_close(S4) ), Bs4, G4),
    check('update writes into the file where it is and reads it back', G4, [0, 99, 2, 255, 10, 13, 7]),
    answer(( stream_open(B, read, [type(binary)], S5), stream_get_byte(S5, _), stream_read_bytes(S5, 100, Bs5), stream_close(S5), length(Bs5, N5) ), N5, G5),
    check('read_bytes past the end answers what there was', G5, 6).

%% swipl's octets (3.16.0): a byte is a character of its code, read or written
octets(D) :-
    path(D, 'b.bin', B),
    answer(( stream_open(B, read, [type(binary)], S6), stream_seek(S6, 3), stream_get_char(S6, C6), stream_close(S6),
             char_code(C6, K6) ), K6, G6),
    check('a character read from a binary stream is its byte', G6, 255),
    answer(( stream_open(B, write, [type(binary)], S7), char_code(E7, 233), stream_put_char(S7, E7), stream_write_text(S7, [97, 252]),
             stream_close(S7), file_bytes(B, Bs7) ), Bs7, G7),
    check('and one written is its byte', G7, [233, 97, 252]).

%% ---- positions --------------------------------------------------------------

positions(D) :-
    section('positions: tell, seek, size'),
    path(D, 'p.bin', P),
    answer(( stream_open(P, write, [type(binary)], S1), numlist(0, 99, Ns1), stream_write_bytes(S1, Ns1), stream_close(S1),
             stream_open(P, read, [type(binary)], S2), stream_position(S2, P0),
             stream_seek(S2, 50), stream_get_byte(S2, B50), stream_position(S2, P51),
             stream_seek(S2, -3, eof), stream_get_byte(S2, B97),
             stream_seek(S2, -10, current), stream_get_byte(S2, B88),
             stream_seek(S2, 0, eof), ( stream_eof(S2) -> E = eof ; E = more ), stream_size(S2, Sz), stream_close(S2) ),
           P0-B50-P51-B97-B88-E-Sz, G1),
    check('seek from the start, the end and here; eof at the end; size 100', G1, 0-50-51-97-88-eof-100),
    answer(( stream_open(P, read, [type(binary)], S3), stream_peek_byte(S3, _), stream_position(S3, Pos3),
             stream_seek(S3, 2, current), stream_get_byte(S3, B3), stream_close(S3) ), Pos3-B3, G3),
    check('a peeked byte is not counted, and a relative seek starts before it', G3, 0-2).

%% ---- SWI's counters and position fields ------------------------------------

counters(D) :-
    section('counters: characters, lines and columns'),
    path(D, 'n.txt', P),
    answer(( stream_open(P, write, S1),
             character_count(S1, C0), line_count(S1, L0), line_position(S1, P0),
             stream_write_text(S1, "ab\nc"),
             character_count(S1, C1), line_count(S1, L1), line_position(S1, P1),
             stream_property(S1, position(Pos1)),
             findall(F-V, stream_position_data(F, Pos1, V), Fields1),
             stream_close(S1) ),
           C0-L0-P0-C1-L1-P1-Fields1, G1),
    check('they start at 0/1/0 and follow what was written',
          G1, 0-1-0-4-2-1-[char_count-4,line_count-2,line_position-1,byte_count-4]),
    answer(( stream_open(P, read, S2),
             get_char(S2, _), get_char(S2, _), get_char(S2, _), get_char(S2, _),
             character_count(S2, C2), line_count(S2, L2), line_position(S2, P2),
             stream_property(S2, position(Pos2)),
             stream_position_data(char_count, Pos2, C2b),
             stream_position_data(line_count, Pos2, L2b),
             stream_position_data(line_position, Pos2, P2b),
             stream_position_data(byte_count, Pos2, B2b),
             stream_close(S2) ),
           C2-L2-P2-C2b-L2b-P2b-B2b, G2),
    check('and follow what was read, matching the position fields',
          G2, 4-2-1-4-2-1-4),
    answer(( stream_open(P, read, [alias(counter_stream)], S3),
             ( is_stream(S3) -> A3 = yes ; A3 = no ),
             ( is_stream(counter_stream) -> B3 = yes ; B3 = no ),
             ( is_stream(no_such_stream) -> D3 = yes ; D3 = no ),
             ( is_stream(_) -> E3 = yes ; E3 = no ),
             stream_close(S3),
             ( is_stream(S3) -> F3 = yes ; F3 = no ),
             ( is_stream(counter_stream) -> H3 = yes ; H3 = no ) ),
           A3-B3-D3-E3-F3-H3, G3),
    check('is_stream knows handles and aliases, not names or variables, and forgets a closed one',
          G3, yes-yes-no-no-no-no),
    answer(( stream_open(P, read, S4), stream_property(S4, position(Pos4)),
             catch(stream_position_data(bad, Pos4, _), E4, true),
             stream_close(S4) ), E4, G4),
    %% swipl's ball is error/1 here, with no context (3.19.0)
    check('an unknown position field is SWI''s domain error', G4, error(domain_error(stream_position_data, bad))).

%% ---- encodings -------------------------------------------------------------

encodings(D) :-
    section('encodings: a text stream in its file''s bytes'),
    path(D, 'enc.txt', P),
    answer(( stream_open(P, write, [type(binary)], B1),
             stream_put_byte(B1, 233), stream_put_byte(B1, 10), stream_put_byte(B1, 65),
             stream_close(B1),
             stream_open(P, read, [encoding(iso_latin_1)], R1),
             get_char(R1, C1), get_code(R1, C2), peek_char(R1, C3),
             read_line_to_codes(R1, L1), stream_close(R1) ),
           C1-C2-C3-L1, G1),
    check('iso_latin_1 reads byte 233 as e-acute, and the rest as itself',
          G1, 'é'-10-'A'-[65]),
    answer(( stream_open(P, write, [encoding(iso_latin_1)], W2),
             put_char(W2, 'é'), put_code(W2, 233), stream_write_text(W2, "é"),
             stream_close(W2), stream_open(P, read, [type(binary)], B2),
             stream_read_all(B2, Bs2), stream_close(B2) ), Bs2, G2),
    check('and writing e-acute puts byte 233 on disk', G2, [233, 233, 233]),
    answer(( stream_open(P, write, [encoding(iso_latin_1)], W3),
             writeq(W3, f('é')), write(W3, '.'), nl(W3), stream_close(W3),
             stream_open(P, read, [encoding(iso_latin_1)], R3),
             stream_read_term(R3, T3), stream_close(R3) ), T3, G3),
    check('read_term reads a Latin-1 term as its character', G3, f('é')),
    path(D, 'oct.txt', O4),
    answer(( stream_open(O4, write, [type(binary)], B4), stream_put_byte(B4, 233),
             stream_close(B4), stream_open(O4, read, [encoding(octet)], R4),
             get_char(R4, C4), stream_close(R4) ), C4, G4),
    check('octet is a byte per character too', G4, 'é').

%% ---- formatted output ------------------------------------------------------

formatted(D) :-
    section('formatted: the engine''s formatter into the file'),
    path(D, 'f.txt', F),
    answer(( stream_open(F, write, S1), stream_format(S1, "~w ~q ~a ~d~n", [f('X', "ab"), 'A b', bar, 42]),
             stream_write(S1, 'A b'), stream_nl(S1), stream_writeq(S1, 'A b'), stream_nl(S1),
             stream_print(S1, [1, 2]), stream_nl(S1), stream_write_canonical(S1, 'A' + b), stream_nl(S1),
             stream_write_term(S1, f('X'), [quoted(true)]), stream_nl(S1), stream_close(S1),
             read_file_to_codes(F, C1), atom_codes(A1, C1) ), A1, G1),
    check('format, write, writeq, print, write_canonical and write_term, each as on the terminal', G1,
          'f(X,[97,98]) \'A b\' bar 42\nA b\n\'A b\'\n[1,2]\n+(\'A\',b)\nf(\'X\')\n'),
    answer(( stream_open(F, write, S2), stream_with_output(S2, ( write(captured), nl, format("~a~n", [and_formatted]) )),
             stream_close(S2), read_file_to_codes(F, C2), atom_codes(A2, C2) ), A2, G2),
    check('stream_with_output sends what a goal prints to the file', G2, 'captured\nand_formatted\n'),
    answer(( stream_open(F, write, S3), stream_format(S3, "~w~n", [first]), stream_flush(S3),
             read_file_to_codes(F, C3), atom_codes(A3, C3), stream_close(S3) ), A3, G3),
    check('stream_flush makes what was written visible to another reader', G3, 'first\n').

%% ---- terms ----------------------------------------------------------------

terms(D) :-
    section('terms: a clause at a time, the engine''s own reader'),
    path(D, 'c.pl', C),
    answer(( stream_open(C, write, S1),
             stream_write_text(S1, "% a comment\nfoo(X, Y) :- X is Y + 1, Y = 'a.b'. /* block . comment */\nbar(\"str.ing\", 0'., [1,2|T]).\nbaz :- X =.. [f, 1].\n\n% trailing comment\n"),
             stream_close(S1),
             stream_open(C, read, S2), stream_read_term(S2, T1), stream_read_term(S2, T2), stream_read_term(S2, T3),
             stream_read_term(S2, T4), stream_close(S2),
             ( T1 = (foo(X1, Y1) :- (X1 is Y1 + 1, Y1 = 'a.b')) -> V1a = clause ; V1a = T1 ),
             ( T2 = bar(Str, 46, [1, 2|_]), atom_codes('str.ing', Str) -> V1b = fact ; V1b = T2 ),
             ( T3 = (baz :- _ =.. [f, 1]) -> V1c = univ ; V1c = T3 ) ), V1a-V1b-V1c-T4, G1),
    check('operators, a quoted dot, a string with a dot, 0''., a comment with a dot, and end_of_file after the last', G1,
          clause-fact-univ-end_of_file),
    answer(( stream_open(C, read, S3), stream_read_terms(S3, Ts3), stream_close(S3), length(Ts3, N3) ), N3, G3),
    check('read_terms reads them all', G3, 3),
    answer(( stream_open(C, append, S4), stream_write_text(S4, "oops(.\n"), stream_close(S4),
             stream_open(C, read, S5), stream_read_terms(S5, _) ), ok, G5),
    ( G5 = error(error(syntax_error(Id5), file(F5, L5, LP5, _))), F5 == C -> V5 = Id5-L5-LP5 ; V5 = G5 ),
    check('a clause that will not read is swipl''s syntax_error(Id) at file(File, Line, LinePos, CharNo)', V5,
          end_of_clause-7-5),
    answer(( stream_open(C, write, S6), stream_write_text(S6, "unfinished(1, 2"), stream_close(S6),
             stream_open(C, read, S7), stream_read_term(S7, _) ), ok, G7), ball(G7, B7),
    check('and a clause the end of the file cut short is swipl''s end_of_file', B7, syntax_error(end_of_file)),
    answer(( stream_open(C, write, S8), stream_write_text(S8, "  % only a comment\n/* and another */\n"), stream_close(S8),
             stream_open(C, read, S9), stream_read_term(S9, T9), stream_close(S9) ), T9, G9),
    check('a file of comments is end_of_file', G9, end_of_file),
    %% AN ESCAPED QUOTE DOES NOT CLOSE ITS QUOTES (1.9.4). The scanner that
    %% finds where a clause ends left a quoted atom at the `\'' and opened
    %% another at the quote that really closed it, so the text up to the
    %% next quote anywhere -- a comment's apostrophe -- was one atom, and
    %% `q('\'')' was read and every clause after it lost
    answer(( stream_open(C, write, S10),
             stream_write_text(S10, "q('\\'').\nr(\"\\\"\").\n%% it's here\nt.\n"),
             stream_close(S10),
             stream_open(C, read, S11), stream_read_terms(S11, Ts11), stream_close(S11) ), Ts11, G11),
    check('an escaped quote inside a quoted atom or a string does not end it', G11, [q(''''), r([34]), t]).

%% ---- the standard three --------------------------------------------------

the_standard_three :-
    section('the standard streams'),
    answer(( stream_input(I), stream_output(O), stream_error(E) ), I-O-E, G1),
    check('stream_input, stream_output and stream_error name slots 0, 1 and 2', G1, '$stream'(0)-'$stream'(1)-'$stream'(2)),
    cocolog(C),
    sh_join(['printf ''one\\ntwo\\n'' | ', C, ' query "use_module(library(stream)), stream_read_line(user_input, L), atom_codes(A, L), stream_read_lines(user_input, Ls), length(Ls, N), write(answer(A-N)), nl" 2>/dev/null'], Cmd2),
    proc_run(Cmd2, 60000, Out2, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out2, A2) -> sub_atom(A2, 7, _, 1, G2) ; G2 = '' ),
    check('user_input reads a child''s stdin, a line and then the rest', G2, 'one-1'),
    sh_join([C, ' query "use_module(library(stream)), stream_format(user_error, \\"answer(~w)~n\\", [stderr])" 2>&1 >/dev/null'], Cmd3),
    proc_run(Cmd3, 60000, Out3, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out3, A3) -> sub_atom(A3, 7, _, 1, G3) ; G3 = '' ),
    check('user_error writes to a child''s stderr', G3, stderr).

%% ---- properties -----------------------------------------------------------

properties(D) :-
    section('stream_property'),
    path(D, 'q.txt', Q),
    answer(( stream_open(Q, write, [type(binary)], S1), findall(P, stream_property(S1, P), Ps1), stream_close(S1) ), Ps1, G1),
    check('ISO''s properties: file_name, mode, type, encoding (3.19.0), direction, position, eof_action, reposition', G1,
          [file_name(Q), mode(write), type(binary), encoding(octet), output, position('$stream_position'(0, 1, 0, 0)),
           eof_action(eof_code), reposition(true)]),
    answer(( stream_open(Q, update, S2), findall(P, stream_property(S2, P), Ps2), stream_close(S2) ), Ps2, G2),
    check('update is input and output both, and an input stream says whether it is at its end', G2,
          [file_name(Q), mode(update), type(text), encoding(utf8), input, output, position('$stream_position'(0, 1, 0, 0)),
           end_of_stream(at), eof_action(eof_code), reposition(true)]),
    answer(( findall(A, stream_property(_, alias(A)), As) ), As, G3),
    check('the standard three carry their aliases', G3, [user_input, user_output, user_error]),
    answer(( stream_open(Q, read, S4), stream_close(S4), findall(S, stream_property(S, file_name(Q)), Ss4) ), Ss4, G4),
    check('a closed stream is gone from the table', G4, []).

%% ---- what goes wrong ------------------------------------------------------

what_goes_wrong(D) :-
    section('what goes wrong'),
    path(D, 'w.txt', W),
    answer(stream_open('/nonexistent/dir/x', read, _), ok, G1), ball(G1, B1),
    check('no such file is existence_error(source_sink, Path)', B1, existence_error(source_sink, '/nonexistent/dir/x')),
    path(D, 'readonly.txt', RO), shl(['touch ', RO, ' && chmod 444 ', RO]),
    (   running_as_root
    ->  format("     (skipped: running as root, who may write a read-only file)~n", [])
    ;   answer(stream_open(RO, write, _), ok, G2), ball(G2, B2),
        check('a file that may not be written is a permission_error naming it', B2, permission_error(open, source_sink, RO))
    ),
    answer(stream_open(W, sideways, _), ok, G3), ball(G3, B3),
    check('a mode nobody defined is a domain error', B3, domain_error(io_mode, sideways)),
    answer(( stream_open(W, write, S4), stream_close(S4), stream_write_text(S4, x) ), ok, G4), ball(G4, B4),
    ( B4 = existence_error(stream, '$stream'(_)) -> V4 = shape ; V4 = B4 ),
    check('a closed stream is an existence_error naming the handle', V4, shape),
    answer(stream_read_line(foo, _), ok, G5), ball(G5, B5),
    check('an atom that names no stream is existence_error(stream, A), ISO''s shape for an alias', B5, existence_error(stream, foo)),
    answer(stream_read_line(f(x), _), ok, G5b), ball(G5b, B5b),
    check('and a term that could be neither is domain_error(stream_or_alias, T)', B5b, domain_error(stream_or_alias, f(x))),
    answer(( stream_close(user_output), close(user_error), write(user_output, '') ), ok, G6),
    check('closing a standard stream does nothing, which is ISO''s rule', G6, ok),
    answer(( stream_open(W, write, S7), stream_close(S7), stream_open(W, read, S7b), catch(stream_get_byte(S7b, _), E7, true), stream_close(S7b) ), E7, G7),
    ( G7 = error(permission_error(input, text_stream, '$stream'(_)), _) -> V7 = shape ; V7 = G7 ),
    check('a byte from a text stream is permission_error(input, text_stream, S), S the handle', V7, shape),
    %% a binary stream's characters are its bytes, swipl's octets (3.16.0;
    %% through 3.15.2 a line from one was permission_error(input, binary_stream, S))
    answer(( stream_open(W, write, [type(binary)], S8w), stream_put_byte(S8w, 97), stream_put_byte(S8w, 233),
             stream_put_byte(S8w, 10), stream_close(S8w),
             stream_open(W, read, [type(binary)], S8), stream_read_line(S8, L8), stream_close(S8) ), L8, G8),
    check('and a line from a binary one is its bytes', G8, [97, 233]),
    answer(( stream_open(W, read, S9), catch(stream_write_text(S9, x), E9, true), stream_close(S9) ), E9, G9),
    ( G9 = error(permission_error(output, stream, '$stream'(_)), _) -> V9 = shape ; V9 = G9 ),
    check('writing to a stream opened for reading', V9, shape),
    answer(( stream_open(W, write, [type(binary)], S10), catch(stream_put_byte(S10, 256), E10, true), stream_close(S10) ), E10, G10),
    ( G10 = error(type_error(byte, 256), _) -> V10 = shape ; V10 = G10 ),
    check('a byte past 255 is a type error', V10, shape),
    answer(( stream_open(W, write, S11), catch(stream_put_char(S11, ab), E11, true), stream_close(S11) ), E11, G11),
    ( G11 = error(type_error(character, ab), _) -> V11 = shape ; V11 = G11 ),
    check('and two characters are no character', V11, shape).

%% ---- ISO's names --------------------------------------------------------

iso_names(D) :-
    section('ISO''s names over the same table'),
    path(D, 'iso.txt', F),
    answer(( open(F, write, S1), write(S1, f('A b', "x")), nl(S1), writeq(S1, 'A b'), nl(S1),
             print(S1, ['A b', '$VAR'(1)]), nl(S1), write_canonical(S1, 'A' + b), nl(S1),
             write_term(S1, g('Y'), [quoted(true)]), nl(S1), format(S1, "~a=~d~n", [n, 42]),
             tab(S1, 2), put_char(S1, x), nl(S1), close(S1),
             read_file_to_codes(F, C1), atom_codes(A1, C1) ), A1, G1),
    %% print/2 quotes and writes '$VAR'(1) as B, swipl's print/1 (2.2.4;
    %% through 2.2.3 it was write/2: [A b,$VAR(1)])
    check('write/2, writeq/2, print/2, write_canonical/2, write_term/3, nl/1, tab/2, put_char/2, and format/3 into a stream', G1,
          'f(A b,[120])\n\'A b\'\n[\'A b\',B]\n+(\'A\',b)\ng(\'Y\')\nn=42\n  x\n'),
    %% writeln/2 (3.9.0): write/2 and a newline, swipl's
    answer(( open(F, write, SWl), writeln(SWl, 'A b'), writeln(SWl, '$VAR'(1)), writeln(SWl, 1 + 2),
             close(SWl), read_file_to_codes(F, CWl), atom_codes(AWl, CWl) ), AWl, GWl),
    check('writeln/2: write/2 and a newline, numbervars as write/1 has them', GWl, 'A b\nB\n1+2\n'),
    answer(( open(F, write, S2), with_output_to(S2, ( write(captured), nl )), close(S2),
             read_file_to_codes(F, C2), atom_codes(A2, C2) ), A2, G2),
    check('with_output_to/2 takes a stream as its sink', G2, 'captured\n'),
    %% the goal's first stream call loads the library inside the capture, which
    %% then ended with a stream nobody had kept (5.3.1: a fault in fclose(3))
    path(D, 'cap.pl', Cap),
    fixture(Cap, ['main :- with_output_to(atom(A), ( write(a), set_output(user_output), write(z) )), print(A), nl.']),
    sh_join(['run ', Cap, ' main'], CapA), cocolog_out(CapA, CapO), atom_codes(CapT, CapO),
    check('library(stream) first loaded by a captured goal', CapT, 'az\n'),
    answer(( open(F, read, S3), get_char(S3, C3a), peek_char(S3, C3b), get_char(S3, C3c), close(S3) ), C3a-C3b-C3c, G3),
    check('get_char/2 and peek_char/2', G3, c-a-a),
    answer(( open(F, read, S4), read_line_to_codes(S4, L4), read_line_to_string(S4, E4), close(S4), atom_codes(A4, L4) ), A4-E4, G4),
    check('read_line_to_codes/2 and read_line_to_string/2, end_of_file after the last', G4, captured-end_of_file),
    answer(( open(F, read, S5), read_stream_to_codes(S5, C5), ( at_end_of_stream(S5) -> E5 = at ; E5 = not ), close(S5) ), C5-E5, G5),
    check('read_stream_to_codes/2 reads the rest, and at_end_of_stream/1 follows', G5, "captured\n"-at),
    answer(( path(D, 'iso.bin', FB), open(FB, write, S6, [type(binary)]), put_byte(S6, 7), put_byte(S6, 200), close(S6),
             open(FB, read, S7, [type(binary)]), get_byte(S7, B7a), peek_byte(S7, B7b), get_byte(S7, B7c), get_byte(S7, B7d), close(S7) ),
           B7a-B7b-B7c-B7d, G7),
    check('put_byte/2, get_byte/2, peek_byte/2, and -1 past the end', G7, 7-200-200-(-1)),
    %% a position is swipl's '$stream_position'(Char, Line, LinePos, Byte)
    %% (3.16.0; through 3.15.2 the byte offset stream_position/2 answers)
    answer(( open(F, read, S8), get_char(S8, _), get_char(S8, _), get_char(S8, _), stream_property(S8, position(P8)),
             get_char(S8, _), set_stream_position(S8, P8), get_char(S8, C8), close(S8) ), P8-C8, G8),
    check('set_stream_position/2 takes the position stream_property/2 answers', G8, '$stream_position'(3, 1, 3, 3)-t),
    answer(open(F, read, notvar), ok, G9), ball(G9, B9),
    check('open/3 with its stream bound is uninstantiation_error, as ISO''s corrigendum says', B9, uninstantiation_error(notvar)),
    answer(( open(F, read, S10), catch(write(S10, x), E10, true), close(S10) ), E10, G10),
    ( G10 = error(permission_error(output, stream, '$stream'(_)), _) -> V10 = shape ; V10 = G10 ),
    check('write/2 to an input stream is permission_error(output, stream, S)', V10, shape),
    answer(( open(F, write, S11), close(S11), catch(format(S11, "x", []), E11, true) ), E11, G11),
    ( G11 = error(existence_error(stream, '$stream'(_)), _) -> V11 = shape ; V11 = G11 ),
    check('format/3 into a closed stream is existence_error(stream, S)', V11, shape),
    %% into a binary one its characters are bytes, and one past 255 is
    %% io_error(write, S), swipl's (3.16.0; through 3.15.2 permission_error)
    answer(( path(D, 'iso2.bin', FB2), open(FB2, write, S12, [type(binary)]), char_code(A12, 233), char_code(B12, 257), format(S12, "x~w", [A12]),
             catch(format(S12, "~w", [B12]), E12, true), close(S12), file_bytes(FB2, Bs12) ), E12-Bs12, G12),
    ( G12 = error(io_error(write, '$stream'(_)), context(system:format/3, _))-Bs -> V12 = Bs ; V12 = G12 ),
    check('and into a binary one its characters as bytes, io_error(write, S) past 255', V12, [120, 233]).

%% ---- aliases ----------------------------------------------------------

aliases(D) :-
    section('aliases: open/4''s alias(A), and the atom as the stream'),
    path(D, 'alias.txt', F),
    answer(( open(F, write, _, [alias(log)]), format(log, "one~n", []), write(log, two), nl(log),
             with_output_to(log, write(three)), close(log),
             read_file_to_codes(F, C1), atom_codes(A1, C1) ), A1, G1),
    check('format/3, write/2, nl/1 and with_output_to/2 all take the alias', G1, 'one\ntwo\nthree'),
    answer(( open(F, read, S2, [alias(src)]), stream_property(S2, alias(A2)), read_line_to_codes(src, L2), close(src), atom_codes(T2, L2) ), A2-T2, G2),
    check('stream_property/2 answers the alias, and reading by it reads the stream', G2, src-one),
    answer(format(log, "x", []), ok, G3), ball(G3, B3),
    %% swipl's error for an atom that names no stream (3.0.0; through 2.16
    %% domain_error(output_sink, A))
    check('a closed stream''s alias is gone: format/3 raises existence_error(stream, A) as for any atom', B3, existence_error(stream, log)),
    answer(( open(F, read, _, [alias(twice)]), catch(open(F, read, _, [alias(twice)]), E4, true), close(twice) ), E4, G4), ball(G4, B4),
    check('an alias in use is permission_error(open, source_sink, alias(A))', B4, permission_error(open, source_sink, alias(twice))),
    answer(open(F, read, _, [alias(user_output)]), ok, G5), ball(G5, B5),
    check('and so is a standard one', B5, permission_error(open, source_sink, alias(user_output))),
    %% the file is opened before the stream argument is asked (3.16.0,
    %% swipl's), and one opened for a stream bound to another term, or an
    %% alias's to another atom, is closed again: swipl's stays open
    answer(( findall(S6, stream_property(S6, type(_)), L6a), catch(open(F, read, notvar), _, true),
             ( open(F, read, other, [alias(here)]) -> R6 = opened ; R6 = failed ),
             findall(T6, stream_property(T6, type(_)), L6b), length(L6a, N6a), length(L6b, N6b) ), R6-N6a-N6b, G6),
    ( G6 = failed-N6-N6 -> V6 = closed ; V6 = G6 ),
    check('an open refused for its stream argument leaves no stream open', V6, closed).

%% ---- the current input and output -------------------------------------

current_io(D) :-
    section('the current input and output'),
    path(D, 'cur.txt', F), path(D, 'cur.pl', P),
    answer(( current_input(I), current_output(O) ), I-O, G1),
    check('the standard ones at the start', G1, '$stream'(0)-'$stream'(1)),
    answer(( open(F, write, S2), set_output(S2), write(through_write1), nl, format("and format/2 ~w~n", [too]),
             put_char(S2, '!'), nl, current_output(O2), set_output(user_output), close(S2),
             read_file_to_codes(F, C2), atom_codes(A2, C2), ( O2 == S2 -> Cur2 = current ; Cur2 = O2 ) ), A2-Cur2, G2),
    check('set_output/1 sends the engine''s own write/1, nl/0 and format/2 to the file, in order with the stream''s', G2,
          'through_write1\nand format/2 too\n!\n'-current),
    answer(( open(F, write, S3), set_output(S3), write(x), close(S3), current_output(O3),
             read_file_to_codes(F, C3), atom_codes(A3, C3) ), A3-O3, G3),
    check('closing the current output makes user_output current again', G3, x-'$stream'(1)),
    answer(( open(P, write, S4), write(S4, 'first(1).'), nl(S4), write(S4, 'second(2).'), nl(S4), close(S4),
             open(P, read, S5), set_input(S5), read(T5a), read_term(T5b, []), read(T5c), set_input(user_input), close(S5) ), T5a-T5b-T5c, G4),
    check('set_input/1, then read/1 and read_term/2 read the current input', G4, first(1)-second(2)-end_of_file),
    %% set_output/1 takes a binary stream, swipl's (3.16.0; through 3.15.2 refused)
    answer(( open(F, write, S6, [type(binary)]), set_output(S6), write(x), set_output(user_output), close(S6),
             file_bytes(F, Bs6) ), Bs6, G6),
    check('set_output/1 takes a binary stream', G6, [120]),
    cocolog(C),
    sh_join([C, ' query "use_module(library(stream)), open(''', F, ''', write, S), set_output(S), format(user_output, \\"answer(terminal)~n\\", []), write(in_file), set_output(user_output), close(S)" 2>/dev/null'], Cmd7),
    proc_run(Cmd7, 60000, Out7, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out7, A7) -> sub_atom(A7, 7, _, 1, G7a) ; G7a = '' ),
    read_file_to_codes(F, C7), atom_codes(F7, C7),
    check('user_output named explicitly still reaches the terminal while a file is the current output', G7a-F7, terminal-in_file).

%% ---- read_term/3's options -----------------------------------------------

read_options(D) :-
    section('read_term/3: variable_names, singletons, variables, and a syntax error'),
    path(D, 'opts.pl', P),
    answer(( open(P, write, S0), write(S0, 'p(X, Y, _Z, X) :- q(Y, W).'), nl(S0), write(S0, 'broken( .'), nl(S0), close(S0),
             open(P, read, S1), read_term(S1, T1, [variable_names(Ns), singletons(Ss), variables(Vs)]),
             catch(read(S1, _), E1, true), close(S1),
             Ns = [X1 = VX, Y1 = VY, Z1 = _, W1 = VW], length(Vs, NV), Ss = ['_Z' = _, SN = SV],
             ( T1 = (p(VX, VY, _, VX) :- q(VY, VW)) -> Shape = same ; Shape = T1 ),
             ( SV == VW -> SVar = w ; SVar = SV ),
             ( E1 = error(syntax_error(M1), file(F1, L1, LP1, C1)), F1 == P -> Err = M1-L1-LP1-C1 ; Err = E1 ) ),
           X1-Y1-Z1-W1-NV-SN-SVar-Shape-Err, G1),
    check('names in the order they appear, _Z among them; _Z and W the singletons, as swipl''s; four variables; then swipl''s syntax error and place', G1,
          'X'-'Y'-'_Z'-'W'-4-'W'-w-same-(end_of_clause-2-8-34)).

%% ---- read_term/3's positions where SWI cannot be asked the same ----------
%% test/files/read_term.pl holds every shape to SWI's; these are the cases
%% a file both systems run cannot write: a seek, which takes bytes here and
%% a '$stream_position' in SWI, a character the pushback gives back whole,
%% and a pipe, whose position SWI counts its own way.

read_positions(D) :-
    section('read_term/3: positions after a seek, a peek and on a pipe'),
    path(D, 'pos.pl', P),
    answer(( open(P, write, S0), write(S0, 'a.'), nl(S0), write(S0, '  b(X).'), nl(S0), close(S0),
             open(P, read, S1),
             read_term(S1, _, [term_position(P1a)]), read_term(S1, _, [term_position(P1b)]),
             stream_seek(S1, 0), read_term(S1, T1c, [term_position(P1c)]),
             P1b = '$stream_position'(_, _, _, B1), stream_seek(S1, B1),
             read_term(S1, T1d, [subterm_positions(P1d), term_position(P1e)]), close(S1),
             functor(T1d, N1d, A1d) ),
           [P1a, P1b, T1c, P1c, P1d, P1e, N1d/A1d], G1),
    check('a seek counts the lines again, to the start or to a byte term_position gave', G1,
          ['$stream_position'(0, 1, 0, 0), '$stream_position'(5, 2, 2, 5), a, '$stream_position'(0, 1, 0, 0),
           term_position(5, 9, 5, 6, [7-8]), '$stream_position'(5, 2, 2, 5), b/1]),
    path(D, 'peek.pl', Q),
    answer(( open(Q, write, S2, [type(binary)]), forall(member(B2, [195, 169, 32, 97, 46, 10]), put_byte(S2, B2)), close(S2),
             open(Q, read, S3), peek_char(S3, C3a), get_char(S3, C3b),
             read_term(S3, T3, [term_position(P3), subterm_positions(Sp3)]), close(S3),
             string_bytes(C3a, K3a, utf8), string_bytes(C3b, K3b, utf8) ),
           K3a-K3b-T3-P3-Sp3, G3),
    check('a two-byte character peeked and given back counts once, then the term after it',
          G3, [195, 169]-[195, 169]-a-'$stream_position'(2, 1, 2, 3)-(2-3)),
    cocolog(C),
    sh_join(['printf ''a.\\n  b(X).\\n'' | ', C, ' --local query "use_module(library(stream)), read_term(user_input, _, []), read_term(user_input, _, [subterm_positions(P), term_position(Q)]), write(answer(P, Q)), nl" 2>/dev/null'], Cmd4),
    proc_run(Cmd4, 60000, Out4, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out4, A4) -> sub_atom(A4, 7, _, 1, G4) ; G4 = Out4 ),
    check('a pipe has no position, and the count is the bytes read from it',
          G4, 'term_position(5,9,5,6,[7-8]),$stream_position(5,2,2,5)'),
    %% a syntax error on a standard stream names it by its alias, as swipl's
    %% does, at the place counted from the bytes read (swipl's user_input
    %% counts its own prompts too: COMPAT.md); then the next clause reads
    sh_join(['printf ''a.\\nfoo(a b).\\nbar.\\n'' | ', C, ' --local query "use_module(library(stream)), read(_), catch(read(_), E, true), read(T), write(answer(E, T)), nl" 2>/dev/null'], Cmd5),
    proc_run(Cmd5, 60000, Out5, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out5, A5) -> sub_atom(A5, 7, _, 1, G5) ; G5 = Out5 ),
    check('a syntax error on user_input is error(syntax_error(Id), stream(user_input, Line, LinePos, CharNo))',
          G5, 'error(syntax_error(operator_expected),stream(user_input,2,6,8)),bar').

%% ---- codes, as the program counts text -----------------------------------
%%
%% In characters, the default since 2.0.0, a code is a code point and goes
%% as its UTF-8; under `text_units = bytes', 1.x's default, a code below 256
%% is a byte and one above goes as its UTF-8, and get_code/2 reads a byte.
%% The second is asked of a child, since the flag is a directive's.

codes(D) :-
    section('codes, as the program counts text: characters, and bytes on request'),
    path(D, 'codes.txt', F),
    answer(( open(F, write, S1), put_code(S1, 97), put_code(S1, 8364), put_code(S1, 233), close(S1),
             file_bytes(F, C1) ), C1, G1),
    check('put_code/2: a code point as its UTF-8', G1, [97, 226, 130, 172, 195, 169]),
    answer(( open(F, read, S2), get_code(S2, K2a), peek_code(S2, K2b), get_code(S2, K2c), close(S2) ), K2a-K2b-K2c, G2),
    check('get_code/2 and peek_code/2 read one character, as atom_codes/2 counts', G2, 97-8364-8364),
    path(D, 'bytes.txt', F4),
    cocolog(C4),
    sh_join(['COCOLOG_TEXT_UNITS=bytes ', C4, ' --local query "use_module(library(stream)), ',
             'open(''', F4, ''', write, S), put_code(S, 97), put_code(S, 8364), put_code(S, 233), close(S), ',
             'open(''', F4, ''', read, R), get_code(R, A), peek_code(R, B), get_code(R, K), close(R), ',
             'read_file_to_codes(''', F4, ''', Cs), write(answer(Cs, A-B-K)), nl" 2>/dev/null'], Cmd4),
    proc_run(Cmd4, 60000, Out4, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out4, A4) -> true ; A4 = Out4 ),
    check('under bytes: a code below 256 is a byte, and get_code/2 reads one', A4,
          'answer([97,226,130,172,233],97-226-226)'),
    answer(( open(F, write, S3), catch(put_code(S3, -1), E3, true), close(S3) ), E3, G3), ball(G3, B3),
    %% swipl's (3.16.0; through 3.15.2 representation_error(character_code))
    check('a negative code is type_error(character, C)', B3, type_error(character, -1)),
    %% a UTF-16 stream writes characters under bytes too (3.19.0): a code
    %% below 256 is no byte there, and nl/1's newline is a unit of two bytes
    path(D, 'bytes16.txt', F5),
    sh_join(['COCOLOG_TEXT_UNITS=bytes ', C4, ' --local query "use_module(library(stream)), ',
             'open(''', F5, ''', write, S, [encoding(utf16le)]), put_code(S, 233), nl(S), close(S), ',
             'open(''', F5, ''', read, R, [type(binary)]), read_stream_to_codes(R, Bs), close(R), ',
             'write(answer(Bs)), nl" 2>/dev/null'], Cmd5),
    proc_run(Cmd5, 60000, Out5, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out5, A5) -> true ; A5 = Out5 ),
    check('under bytes: a UTF-16 stream takes a code as a character, nl/1 as one', A5, 'answer([233,0,10,0])'),
    %% a seek is counted again from after the BOM the open read, no
    %% character (3.19.0)
    path(D, 'bom.txt', F6),
    answer(( open(F6, write, S6, [bom(true)]), write(S6, abc), close(S6),
             open(F6, read, R6), stream_seek(R6, 4), character_count(R6, C6), byte_count(R6, B6),
             get_char(R6, K6), close(R6) ), C6-B6-K6, G6),
    check('a seek past a BOM counts from after it', G6, 1-4-b),
    %% a UCS-4 value past U+10FFFF is U+FFFD, where swipl's hands the
    %% number on (COMPAT.md): no character holds it here
    path(D, 'ucs.txt', F7),
    answer(( open(F7, write, W7, [type(binary)]), forall(member(B7, [0, 0, 17, 0]), put_byte(W7, B7)), close(W7),
             open(F7, read, R7, [encoding(wchar_t)]), read_stream_to_codes(R7, C7), close(R7) ), C7, G7),
    check('a UCS-4 value past U+10FFFF reads as U+FFFD', G7, [65533]).

%% ---- the sink: what the engine does with no module, and cell 0 -------------

sinks :-
    section('format/3''s sink without the module, and the cell-zero sentinel'),
    cocolog(C),
    %% A QUERY'S FIRST TERM IS HEAP CELL 0, and format/2's "plain stdout" was
    %% cell index 0 until 1.8.34: this atom took that path and printed.
    sh_join([C, ' query "catch(format(nosuch_sink, x, []), error(E, _), true), write(answer(E)), nl" 2>/dev/null'], Cmd1),
    proc_run(Cmd1, 60000, Out1, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out1, A1) -> sub_atom(A1, 7, _, 1, G1) ; G1 = '' ),
    check('an unknown atom sink raises even as a query''s first term', G1, 'existence_error(stream,nosuch_sink)'),
    sh_join([C, ' query "format(''~w~n'', [plain]), format(atom(A), ''~w'', [a]), write(answer(A)), nl" 2>/dev/null'], Cmd2),
    proc_run(Cmd2, 60000, Out2, _),
    ( re_first_atom('plain', Out2, _), re_first_atom('answer\\([^\n]*\\)', Out2, A2) -> sub_atom(A2, 7, _, 1, G2) ; G2 = Out2 ),
    check('format/2 still prints, and atom(A) still captures, with no module loaded', G2, a).

%% ---- a pushback with no memory for it (3.64.5) ------------------------------
%%
%% A FIFO has no place to seek to, so the BOM check a text read makes at its
%% open gives the bytes it read back with ungetc(3), and a byte the FILE's
%% buffer no longer holds -- a read that came to the end of what was there,
%% as one of a FIFO holding a single byte does -- goes into a backup area
%% glibc allocates, 128 bytes. test/refuse.c refuses each request of 128
%% bytes such an open makes, in turn, each in a directory of its own with a
%% writer of one byte: every run must read that byte and then end_of_file,
%% or say why it could not -- open/3's resource_error(memory), another
%% refusal's, fopen(3)'s existence_error as swipl's pl-error.c makes it, or
%% the end a host out of memory comes to (exit 2, nothing printed) -- and
%% the pushback's own refusal must be among them. The first cut of 3.64.5
%% asked nothing of the ungetc, and the run whose pushback was refused read
%% end_of_file at once.
pushback_refused(D) :-
    section('a pushback with no memory for it'),
    path(D, pb, Dir),
    (   refuse_shim(Dir, Shim)
    ->  path(Dir, 'pb.pl', File), pb_fixture(File),
        path(Dir, 'pb.sh', Sweep), pb_sweep(Sweep),
        cocolog(C),
        sh_join(['sh ', Sweep, ' ', C, ' ', Shim, ' ', File], Cmd),
        shell(Cmd, Out, _, 300000),
        check('each request of 128 bytes refused in turn: the byte read, or why not said', Out, clean)
    ;   true
    ).

%% the program: one line, what the open and two reads of `f' came to
pb_fixture(Path) :-
    fixture(Path,
            [ ':- use_module(library(stream)).',
              'rf_mark(N) :- catch(( getenv(N, _) -> true ; true ), _, true).',
              'pb_said(O, S) :- O == opened, !, get_char(S, C1), get_char(S, C2), close(S), writeq(read(C1, C2)).',
              'pb_said(error(resource_error(memory), context(system:open/3, _)), _) :- !, write(''memory(open)'').',
              'pb_said(error(resource_error(memory), _), _) :- !, write(memory).',
              'pb_said(error(existence_error(source_sink, f), context(_, ''Cannot allocate memory'')), _) :- !, write(existence).',
              'pb_said(O, _) :- writeq(caught(O)).',
              'main :- rf_mark(''REFUSE_ON''), catch(( open(f, read, S), O = opened ), E, O = E), rf_mark(''REFUSE_OFF''), pb_said(O, S), nl.' ]).

pb_sweep(Path) :-
    fixture(Path,
            [ '# pb.sh COCOLOG SHIM FILE: `COCOLOG run FILE main'' once for each request',
              '# of 128 bytes it makes between its marks, that one refused, in a',
              '# directory of its own whose FIFO `f'' a writer puts one byte into: a',
              '# writer left over from a run that never opened its FIFO opens no other.',
              '# Prints clean when every run said one of the answers allowed and one',
              '# of them memory(open), else what was wrong.',
              'c=$1; shim=$2; f=$3; d=$(dirname "$f")',
              'fifo() { mkdir -p "$d/fifo$1" && cd "$d/fifo$1" && mkfifo f && ( timeout 20 sh -c ''printf a > f'' > /dev/null 2>&1 & ); }',
              'fifo 0',
              'n=$( REFUSE_REPORT=1 REFUSE_SIZE=128 LD_PRELOAD=$shim $c --local run $f main 2>&1 >/dev/null | sed -n ''s/^REFUSE count //p'' )',
              '[ -n "$n" ] && [ "$n" -gt 0 ] || { echo nocount; exit 0; }',
              'bad=""; seen=0; i=1',
              'while [ $i -le $((n + 2)) ]; do',
              '  fifo $i',
              '  o=$( timeout 30 env REFUSE_N=$i REFUSE_SIZE=128 LD_PRELOAD=$shim $c --local run $f main 2>/dev/null ); x=$?',
              '  case "$o $x" in',
              '    "read(a,end_of_file) 0"|"memory 0"|"existence 0"|" 2") ;;',
              '    "memory(open) 0") seen=1;;',
              '    *) bad="$bad #$i:$o $x";;',
              '  esac',
              '  i=$((i + 1))',
              'done',
              'if [ -n "$bad" ]; then echo "wrong of $n:$bad" | cut -c1-400',
              'elif [ $seen = 1 ]; then echo clean',
              'else echo "no memory(open) of $n"; fi' ]).

%% ---- a read with no memory for it (3.64.6) ----------------------------------
%%
%% A clause the reader was refused memory for -- its table of variables, a
%% variable name's copy, a token's buffer, the heap the term is built on --
%% is no term, and no syntax error either: read_term/3 raises
%% resource_error(memory), as the text builtins do, or the machine is
%% finished and the run ends as a host out of memory ends (exit 2, nothing
%% printed). test/refuse.c refuses each request a read_term/3 makes in
%% turn, one at a time and two in a row: every run must read the clause as
%% written, its variables shared and named, or say one of those two, and a
%% single refusal must be raised as memory at least once. Through 3.64.5 the
%% reader's `out of memory' reached library(stream) as any failure of the
%% reader does, and was raised as a syntax error with no id swipl has.
read_refused(D) :-
    section('a read with no memory for it'),
    path(D, rd, Dir),
    (   refuse_shim(Dir, Shim)
    ->  path(Dir, 'rd.pl', File), rd_fixture(File),
        path(Dir, 't.pl', Text),
        fixture(Text, ['f(Alpha, Beta, [Alpha|Gamma], "s", ''q r'', 1.5, Beta).']),
        path(Dir, 'rd.sh', Sweep), rd_sweep(Sweep),
        cocolog(C),
        sh_join(['sh ', Sweep, ' ', C, ' ', Shim, ' ', File], Cmd),
        shell(Cmd, Out, _, 300000),
        check('each request of a read refused in turn, once and twice: the clause, or memory said (B, B2)', Out, clean)
    ;   true
    ).

%% the program: one line, what a read of `t.pl' came to. A first read before
%% the marks compiles what a read calls, so the requests between them are
%% the read's own: some ten, where a first read's are two hundred
rd_fixture(Path) :-
    fixture(Path,
            [ ':- use_module(library(stream)).',
              'rf_mark(N) :- catch(( getenv(N, _) -> true ; true ), _, true).',
              'rd_said(got(T, V)) :- V = [''Alpha''=A, ''Beta''=B, ''Gamma''=G], T == f(A, B, [A|G], [115], ''q r'', 1.5, B), !, write(read).',
              'rd_said(error(resource_error(memory), _)) :- !, write(memory).',
              'rd_said(O) :- writeq(caught(O)).',
              'rd_warm :- open(''t.pl'', read, S), read_term(S, _, [variable_names(_)]), close(S).',
              'main :- rd_warm, open(''t.pl'', read, S), rf_mark(''REFUSE_ON''), catch(( read_term(S, T, [variable_names(V)]), O = got(T, V) ), E, O = E), rf_mark(''REFUSE_OFF''), close(S), rd_said(O), nl.' ]).

rd_sweep(Path) :-
    fixture(Path,
            [ '# rd.sh COCOLOG SHIM FILE: `COCOLOG run FILE main'' in FILE''s directory',
              '# once for each request the read between its marks makes, that one',
              '# refused, and again with that one and the next refused: a growth',
              '# refused outright. Prints clean when every run read the clause, said',
              '# memory, or ended as a host out of memory ends, and a single refusal',
              '# said memory at least once; else what was wrong.',
              'c=$1; shim=$2; f=$3; cd "$(dirname "$f")" || exit 1',
              'n=$( REFUSE_REPORT=1 LD_PRELOAD=$shim $c --local run $f main 2>&1 >/dev/null | sed -n ''s/^REFUSE count //p'' )',
              '[ -n "$n" ] && [ "$n" -gt 0 ] || { echo nocount; exit 0; }',
              'bad=""; seen=0',
              'for k in 1 2; do',
              '  i=1',
              '  while [ $i -le $((n + 1)) ]; do',
              '    o=$( timeout 30 env REFUSE_N=$i REFUSE_RUN=$k LD_PRELOAD=$shim $c --local run $f main 2>/dev/null ); x=$?',
              '    case "$o $x" in',
              '      "read 0"|" 2") ;;',
              '      "memory 0") [ $k = 1 ] && seen=1;;',
              '      *) bad="$bad #$k.$i:$o $x";;',
              '    esac',
              '    i=$((i + 1))',
              '  done',
              'done',
              'if [ -n "$bad" ]; then echo "wrong of $n:$bad" | cut -c1-400',
              'elif [ $seen = 1 ]; then echo clean',
              'else echo "no memory of $n"; fi' ]).

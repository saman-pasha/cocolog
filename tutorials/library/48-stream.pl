%% LIBRARY 48 -- library(stream): files as streams -- bytes, characters, lines,
%% terms and formatted text
%%
%%     ./cocolog run tutorials/library/48-stream.pl main
%%
%% TIER 2: `use_module(library(stream))', a `.so' from `modules/stream'. It
%% needs nothing but a C compiler: `sh modules/stream/build.sh'. And since
%% 3.66.0 a first call of any of its predicates -- open/3, read_term/2,
%% stream_open/3 -- loads it where nothing defines the name, as swipl's
%% autoloader loads a library; this lesson still says so at its head.
%%
%% BEFORE THIS, A PROGRAM'S ONLY WAY INTO A FILE WAS `read_file_to_codes/2'
%% and its only way out was the shell. A stream is a HANDLE -- '$stream'(N),
%% a slot in the module's table, the shape a socket has in library(tcp) --
%% opened on a path in one of four modes and one of two KINDS:
%%
%%     stream_open(+Path, +Mode, -S)            read | write | append | update; text
%%     stream_open(+Path, +Mode, +Opts, -S)     type(text) or type(binary)
%%     stream_close(+S)   stream_flush(+S)   stream_eof(+S)
%%     stream_position(+S, -Bytes)   stream_seek(+S, +Bytes)   stream_seek(+S, +Off, bof|current|eof)
%%     stream_size(+S, -Bytes)   stream_property(?S, ?P)
%%     stream_input(-S)  stream_output(-S)  stream_error(-S)      stdin, stdout, stderr
%%
%% and the predicates come in three kinds, as ISO sorts them:
%%
%%     BINARY     stream_get_byte/2  stream_peek_byte/2  stream_put_byte/2
%%                stream_read_bytes/3  stream_write_bytes/2
%%     TEXT       stream_get_char/2  stream_peek_char/2  stream_put_char/2
%%                stream_read_line/2  stream_read_lines/2  stream_write_text/2  stream_nl/1
%%     FORMATTED  stream_format/3  stream_write/2  stream_writeq/2  stream_print/2
%%                stream_write_canonical/2  stream_write_term/3  stream_with_output/2
%%                stream_read_term/2  stream_read_terms/2
%%     EITHER     stream_read_all/2
%%
%% A byte from a text stream is a permission_error rather than a quiet read
%% of the wrong thing -- which is what the kind is FOR -- and a binary
%% stream's characters are its bytes, one character a byte (swipl's octet
%% encoding; a character past 255 written into one is io_error(write, S)).
%% A text stream's character is a UTF-8 character, however
%% many bytes it takes; a line and a whole file come back as CODES, the
%% shape every text predicate in this family takes. FORMATTED output is
%% the engine's own `format/2', `write/1', `writeq/1' and `print/1'
%% spelled into the file, so a file and the terminal never disagree;
%% formatted INPUT is the engine's own reader over one clause at a time,
%% operators and all, so a file this reads is a file cocolog would consult.
%%
%% AND ISO'S NAMES ARE THE SAME TABLE UNDER THE STANDARD'S SPELLING, loaded
%% with the module and no other way:
%%
%%     open/3,4  close/1,2  current_input/1  current_output/1  set_input/1  set_output/1
%%     get_char/1,2  peek_char/1,2  put_char/1,2  get_code/1,2  peek_code/1,2  put_code/1,2
%%     get_byte/1,2  peek_byte/1,2  put_byte/1,2  read/1,2  read_term/2,3 (variable_names,
%%     variables, singletons, term_position, subterm_positions)
%%     write/2  writeq/2  print/2  write_canonical/2  write_term/3  nl/1  tab/2
%%     flush_output/1  at_end_of_stream/0,1  set_stream_position/2
%%     read_line_to_codes/2  read_line_to_string/2  read_stream_to_codes/2
%%
%% and `format/3' and `with_output_to/2' take a stream or its alias as their
%% sink. `open/4''s alias(A) makes the atom A the stream; `set_output/1' sends
%% the engine's own `write/1', `nl/0' and `format/2' into the file too.
%%
%% THIS FILE WRITES TO /tmp AND READS ITSELF BACK, which is the whole
%% argument: nothing below is claimed that the file on disk does not show.

:- use_module(library(stream)).

main :-
    Dir = '/tmp/cocolog-stream-lesson',
    ( exists_directory(Dir) -> true ; make_directory(Dir) ),
    atom_concat(Dir, '/notes.txt', Notes),
    atom_concat(Dir, '/data.bin', Data),
    atom_concat(Dir, '/facts.pl', Facts),

    format("~n-- text: lines out, and lines back in~n"),
    stream_open(Notes, write, W),
    stream_write_text(W, 'first line'), stream_nl(W),
    stream_write_text(W, "second, as codes"), stream_nl(W),
    stream_close(W),
    stream_open(Notes, read, R),
    stream_read_line(R, L1), atom_codes(A1, L1),
    must('the first line, its newline off', A1, 'first line'),
    stream_read_line(R, L2), atom_codes(A2, L2),
    must('the second', A2, 'second, as codes'),
    stream_read_line(R, L3),
    must('and end_of_file after the last', L3, end_of_file),
    stream_close(R),
    stream_open(Notes, append, Ap), stream_write_text(Ap, 'third, appended'), stream_nl(Ap), stream_close(Ap),
    stream_open(Notes, read, R2), stream_read_lines(R2, Lines), stream_close(R2),
    length(Lines, NLines),
    must('append adds a line, and read_lines reads them all', NLines, 3),

    format("~n-- characters, which are UTF-8~n"),
    stream_open(Notes, write, W2), stream_put_char(W2, 'é'), stream_put_char(W2, x), stream_close(W2),
    stream_open(Notes, read, R3),
    stream_get_char(R3, C1), stream_peek_char(R3, C2), stream_get_char(R3, C3), stream_get_char(R3, C4),
    stream_close(R3),
    must('get_char reads a whole character, peek_char leaves it', [C1, C2, C3, C4], ['é', x, x, end_of_file]),
    stream_size_of(Notes, Sz),
    must('two characters, three bytes on disk', Sz, 3),

    format("~n-- binary: bytes, positions, a seek~n"),
    stream_open(Data, write, [type(binary)], B),
    numlist(0, 9, Ns), stream_write_bytes(B, Ns), stream_put_byte(B, 255),
    stream_close(B),
    stream_open(Data, read, [type(binary)], RB),
    stream_get_byte(RB, B0), stream_read_bytes(RB, 3, B123), stream_position(RB, Pos),
    stream_seek(RB, -1, eof), stream_get_byte(RB, Last), stream_get_byte(RB, Past),
    stream_size(RB, Size), stream_close(RB),
    must('get_byte, read_bytes, and where that leaves the position', B0-B123-Pos, 0-[1,2,3]-4),
    must('seek from the end, the last byte, then -1', Last-Past, 255-(-1)),
    must('the size is the file''s', Size, 11),
    stream_open(Data, update, [type(binary)], U),
    stream_seek(U, 5), stream_put_byte(U, 99), stream_close(U),
    stream_open(Data, read, [type(binary)], RB2), stream_read_all(RB2, All), stream_close(RB2),
    must('update writes into the middle of a file', All, [0,1,2,3,4,99,6,7,8,9,255]),
    stream_open(Data, read, [type(binary)], RB3),
    stream_seek(RB3, 5), stream_get_char(RB3, Ch), stream_close(RB3),
    must('a binary stream''s characters are its bytes', Ch, c),
    stream_open(Notes, read, RT),
    catch(stream_get_byte(RT, _), error(E1, _), true),
    stream_close(RT),
    must('a byte from a text stream is refused by name', E1, permission_error(input, text_stream, RT)),

    format("~n-- formatted: the engine's own spelling, into the file~n"),
    stream_open(Notes, write, W3),
    stream_format(W3, "~w owes ~a ~d euros~n", ['Omar', 'Priya', 40]),
    stream_writeq(W3, 'a quoted atom'), stream_nl(W3),
    %  write_canonical writes no operator, as swipl's: +(point(1,2),3)
    stream_write_canonical(W3, point(1, 2) + 3), stream_nl(W3),
    stream_with_output(W3, ( write(anything), write(' a goal prints'), nl )),
    stream_close(W3),
    read_file_to_codes(Notes, Cs), atom_codes(Text, Cs),
    must('format, writeq, write_canonical and a captured goal', Text,
         'Omar owes Priya 40 euros\n\'a quoted atom\'\n+(point(1,2),3)\nanything a goal prints\n'),

    format("~n-- terms: a clause at a time, the reader consult uses~n"),
    stream_open(Facts, write, W4),
    stream_format(W4, "% facts a program wrote~n", []),
    forall(member(P, [alice-42, bob-7]), ( P = N-Age, stream_writeq(W4, person(N, Age)), stream_write_text(W4, '.'), stream_nl(W4) )),
    stream_write_text(W4, "adult(X) :- person(X, A), A >= 18.  /* a rule, with a . in a comment */\n"),
    stream_close(W4),
    stream_open(Facts, read, R4),
    stream_read_term(R4, T1), stream_read_term(R4, T2), stream_read_term(R4, T3), stream_read_term(R4, T4),
    stream_close(R4),
    must('two facts', [T1, T2], [person(alice, 42), person(bob, 7)]),
    ( T3 = (adult(V) :- (person(V, VA), VA >= 18)) -> Rule = read ; Rule = T3 ),
    must('a rule with operators, read as consult would read it', Rule, read),
    must('and end_of_file after the comment', T4, end_of_file),
    stream_open(Facts, read, R5), stream_read_terms(R5, Ts), stream_close(R5),
    length(Ts, NTs),
    must('read_terms reads them all', NTs, 3),

    format("~n-- the standard streams are streams too~n"),
    stream_output(Out),
    stream_format(Out, "     this line went through stream_format(user_output, ...)~n", []),
    stream_property(Out, alias(Alias)),
    must('stdout is slot 1, alias user_output', Out-Alias, '$stream'(1)-user_output),
    stream_close(user_output),
    stream_format(user_output, "     and closing it did nothing, which is ISO's rule~n", []),

    format("~n-- what goes wrong is an error that names the thing~n"),
    catch(stream_open('/no/such/file', read, _), error(E3, _), true),
    must('no such file', E3, existence_error(source_sink, '/no/such/file')),
    stream_open(Notes, read, R6), stream_close(R6),
    catch(stream_read_line(R6, _), error(E4, _), true),
    must('a closed stream', E4, existence_error(stream, R6)),
    catch(stream_get_byte(not_a_stream, _), error(E5, _), true),
    must('an atom that names no stream', E5, existence_error(stream, not_a_stream)),
    catch(stream_get_byte(f(x), _), error(E6, _), true),
    must('a term that could not be one', E6, domain_error(stream_or_alias, f(x))),

    iso_names(Dir),
    format("~ndone~n").

%% The same streams, under the names every Prolog book uses.
iso_names(Dir) :-
    atom_concat(Dir, '/iso.pl', Iso),
    atom_concat(Dir, '/log.txt', Log),

    format("~n-- ISO's names: open, write, read_term~n"),
    open(Iso, write, W),
    writeq(W, likes('Mary', "wine")), write(W, '.'), nl(W),
    %% as text: ~q would write a variable as the name it has HERE, _G123
    write(W, 'p(X, Y) :- q(X, _Z, Y, W2), r(W2).'), nl(W),
    close(W),
    open(Iso, read, R),
    read(R, T1),
    read_term(R, T2, [variable_names(Names), singletons(Singles),
                      term_position(At), subterm_positions(Parts)]),
    read(R, T3),
    close(R),
    must('read/2 reads a term', T1, likes('Mary', [119, 105, 110, 101])),
    Names = [NX = X, NY = Y, NZ = Z, NW = W3],
    must('read_term/3 names the variables, in the order they appear', [NX, NY, NZ, NW], ['X', 'Y', '_Z', 'W2']),
    ( T2 = (p(X, Y) :- q(X, Z, Y, W3), r(W3)) -> Shape = same ; Shape = T2 ),
    must('and the term is the one the names name', Shape, same),
    findall(NS, member(NS = _, Singles), Once),
    must('_Z is written once, and is named: of the names only _ itself is not', Once, ['_Z']),
    %% WHERE IT STOOD, as SWI answers it: the first line, likes(...) and
    %% its full stop, is 33 characters, so the rule begins at character 33,
    %% line 2, column 0, byte 33; and each part of it has its span, an
    %% operator or a name its own -- here the clause from 33 to 66, its
    %% `:-' at 41 to 43, its head p(X, Y) with p at 33 and X and Y after
    must('term_position/1: character, line, column and byte where the term begins',
         At, '$stream_position'(33, 2, 0, 33)),
    Parts = term_position(From, To, OpFrom, OpTo, [Head, _]),
    must('subterm_positions/1: the clause, its operator and its head',
         [From-To, OpFrom-OpTo, Head], [33-66, 41-43, term_position(33, 40, 33, 34, [35-36, 38-39])]),
    must('then end_of_file', T3, end_of_file),

    format("~n-- an alias, and set_output~n"),
    open(Log, write, _, [alias(log)]),
    format(log, "via the alias~n", []),
    set_output(log),
    write('via write/1, which knows nothing of streams'), nl,
    set_output(user_output),
    close(log),
    open(Log, read, L),
    read_line_to_codes(L, C1), read_line_to_codes(L, C2), read_line_to_codes(L, C3),
    close(L),
    atom_codes(A1, C1), atom_codes(A2, C2),
    must('format/3 by alias, then the engine''s write/1 through set_output/1', [A1, A2, C3],
         ['via the alias', 'via write/1, which knows nothing of streams', end_of_file]),

    %% A CODE IS A CODE POINT, as atom_codes/2 counts it -- since 2.0.0; a
    %% program that says `:- set_prolog_flag(text_units, bytes).' (1.x's
    %% default) gets the euro sign's three bytes from get_code, one a call
    format("~n-- codes are characters, as atom_codes/2 counts them~n"),
    open(Log, write, P), put_code(P, 8364), close(P),
    open(Log, read, G), get_code(G, K1), get_code(G, K2), close(G),
    size_file(Log, Z3),
    must('put_code writes a code point as its UTF-8, get_code reads it whole', [K1, K2, Z3], [8364, -1, 3]).

stream_size_of(Path, Size) :- stream_open(Path, read, S), stream_size(S, Size), stream_close(S).

must(What, Got, Want) :-
    (   Got == Want
    ->  format("     ok: ~w -> ~q~n", [What, Got])
    ;   format("     ~w = ~q  BUT THIS LESSON SAYS ~q~n", [What, Got, Want]),
        fail
    ).

%% The Files module, checked against SWI-Prolog.
%%
%% EVERY CASE IS ONE PROLOG FILE RUN TWICE -- once by swipl and once by
%% cocolog, in a freshly made empty directory that is the same absolute path
%% both times -- and the two outputs compared byte for byte. A library that
%% claims to be SWI's has to be checked against SWI rather than against its
%% own author, and this is the only way to do that which cannot be fooled by
%% the author's idea of what SWI does. It has already caught one:
%% `file_name_extension' on '.bashrc'.
%%
%% It SKIPS when there is no swipl, because "no SWI here" and "the library
%% is wrong" are different findings -- the same rule the database suites
%% follow.
%%
%% IT ALSO SKIPS WHEN THE SWIPL IS NOT THE REFERENCE 9.0.4. These cases are
%% 9.0.4's answers (the repository's target), and SWI 10 answers differently
%% in ways no case can agree with both: the text of a float
%% (`9007199254740992.0' for `9.007199254740992e+15'), a NaN's order and
%% what max/min pick, `float/1' of a NaN, the float flags' default checks,
%% `print/1''s numbervars for a huge integer, quoted writes (`\'` where the
%% engine writes `'''), and the deprecation warning a load of a file found
%% through the working directory now prints. "A different SWI here" is a
%% fact about the machine, as no SWI is.
%%
%%   apt-get install swi-prolog-nox     # or your system's equivalent;
%%                                      # 9.0.4 for the comparison
%%
%% The sandbox is the same path for both runs so that anything derived from
%% the working directory -- absolute_file_name/2, working_directory/2 --
%% compares equal. Each case gets a fresh one, and a case may leave whatever
%% it likes.
%%
%%     cocolog -s test/files.pl                from the checkout root
%%     cocolog -s test/files.pl -- stat        one case
%%
%% The cases are test/files/*.pl; this was test/files/run.sh. Both runs of
%% a case are children by definition -- one of them is another Prolog.

:- use_module('test/prelude.pl').

main :-
    ( getenv('SWIPL', Swipl) -> true ; Swipl = swipl ),
    sh_join(['command -v ', Swipl, ' >/dev/null 2>&1'], Have),
    (   sh_exit(Have, 0)
    ->  true
    ;   sh_join(['no ', Swipl, ' to compare against'], Why), skip(Why)
    ),
    swipl_reference(Swipl),
    ( getenv('TMPDIR', Tmp) -> true ; Tmp = '/tmp' ),
    atom_concat(Tmp, '/cocolog_files_sandbox', Sandbox),
    (   current_prolog_flag(argv, [_, One|_])
    ->  Cases = [One]
    ;   cases(Cases)
    ),
    forall(member(C, Cases), one_case(Swipl, Sandbox, C)),
    shl(['rm -rf ', Sandbox]),
    (   nb_current(files_md5, built(So))
    ->  file_directory_name(So, Built), shl(['rm -rf ', Built])
    ;   true
    ),
    checks_done.

%% THE SWIPL IS 9.0.4, or the case stops by name: a 10.x answers some of
%% these differently (the header says which), and a comparison with it would
%% report the reference's answers as a failure of cocolog. Answered by the
%% version line swipl itself prints, so `SWIPL' may name any path.
swipl_reference(Swipl) :-
    sh_join([Swipl, ' --version'], Cmd),
    shell(Cmd, Ver, _),
    (   sub_atom(Ver, _, _, _, ' version 9.0.4 ')
    ->  true
    ;   atom_concat('not the reference SWI 9.0.4: ', Ver, Why), skip(Why)
    ).

cases(Cases) :-
    directory_files('test/files', Fs),
    findall(C, ( member(F, Fs), atom_concat(C, '.pl', F) ), Cs),
    msort(Cs, Cases).

%% Fixtures a case needs before it runs. Named after the case so that adding
%% one is adding a clause here and a file next door, and so that a case that
%% needs nothing says so by not appearing.
fixtures(stat, Sandbox) :- !,
    atom_concat(Sandbox, '/five.txt', Five), write_file_from_codes(Five, "hello"),
    atom_concat(Sandbox, '/empty.txt', Empty), write_file_from_codes(Empty, []),
    shl(['cd ', Sandbox, ' && ln -s five.txt link.txt']),
    %% a time with a fraction, the same instant for both runs (GNU and BSD
    %% touch both read this form). swipl reads the fraction only where
    %% `struct stat' has `st_mtim', which Darwin's has not, so there the
    %% fixture is a whole second and the two still compare
    shl_atom(['uname -s'], Sys),
    ( Sys == 'Darwin' -> When = '2026-10-28T12:00:00Z' ; When = '2026-10-28T12:00:00.75Z' ),
    shl(['cd ', Sandbox, ' && touch -d ', When, ' frac.txt']).
fixtures(loaded, Sandbox) :- !,
    atom_concat(Sandbox, '/sib.pl', Sib),
    fixture(Sib, ['sib_a(1).', 'sib_b(X) :- sib_a(X).']).
fixtures(consult, Sandbox) :- !,
    atom_concat(Sandbox, '/a.pl', A), fixture(A, ['a(1).', 'a(2).']),
    atom_concat(Sandbox, '/b.pl', B), fixture(B, ['b(x).']),
    atom_concat(Sandbox, '/d.pl', D),
    fixture(D, [':- initialization(writeln(init_d)).', ':- writeln(directive_d).', 'd(1).']),
    atom_concat(Sandbox, '/e.pl', E), fixture(E, [':- [b].', 'e(1).']).
%% each version at a time of its own, whole seconds (BSD touch reads them
%% too): r2.pl a second after r.pl, r3.pl an hour before it, so that
%% if(changed) has a newer file and an older one to tell apart
fixtures(reload, Sandbox) :- !,
    forall(member(F-Lines-When,
                  [ 'r.pl'-[':- writeln(read_r_v1).', 'rp(1).', 'rq(1).']-'2026-10-28T12:00:00Z',
                    'r2.pl'-[':- writeln(read_r_v2).', 'rp(2).']-'2026-10-28T12:00:01Z',
                    'r3.pl'-[':- writeln(read_r_v3).', 'rp(3).', 'rq(3).']-'2026-10-28T11:00:00Z',
                    'c.pl'-[':- writeln(read_c_v1).', 'cp(1).', 'cq(1).']-'2026-10-28T12:00:00Z',
                    'c2.pl'-[':- writeln(read_c_v2).', 'cp(2).']-'2026-10-28T12:00:01Z',
                    'g.pl'-[':- writeln(read_g_v1).', ':- dynamic gd/1.', 'gd(file).']-'2026-10-28T12:00:00Z',
                    'g2.pl'-[':- writeln(read_g_v2).', ':- dynamic gd/1.', 'gd(file2).']-'2026-10-28T12:00:01Z' ]),
           ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines),
             shl(['touch -d ', When, ' ', P]) )).
%% the libraries the reload case reads again (`lrl/2'), in the sandbox's
%% library/: a file of facts, a module, and one a directory down, each at
%% 12:00:00, so that the case's touch makes lr_a.pl newer; lr_u.pl starts
%% with a BOM, which names UTF-8 to swipl too, whose default is the locale's
fixtures(library_reload, Sandbox) :- !,
    shl(['mkdir -p ', Sandbox, '/library/sub']),
    forall(lrl(F, Lines),
           ( atomic_list_concat([Sandbox, '/library/', F], P), fixture(P, Lines),
             shl(['touch -d 2026-10-28T12:00:00Z ', P]) )).
%% each file and the versions the case renames in its place, a version a
%% list of lines (`ro/2')
fixtures(reload_order, Sandbox) :- !,
    forall(ro(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% the versions the case renames in f.pl's place (`ow/2')
fixtures(own_reload, Sandbox) :- !,
    forall(ow(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% the md5 fixture (below) in the sandbox's library/, which cocolog searches
%% after $COCOLOG_LIBRARY and swipl does not search at all: swipl's
%% use_module(library(md5)) takes its own
fixtures(module_context, Sandbox) :- !,
    md5_fixture(built(So)),
    atom_concat(Sandbox, '/library', Lib),
    shl(['mkdir -p ', Lib, ' && cp ', So, ' ', Lib, '/md5.so']).
%% a module whose meta-predicates the case calls, whose clauses call them
%% from inside it, and whose directives call them as it loads
fixtures(meta_args, Sandbox) :- !,
    atom_concat(Sandbox, '/ma_mod.pl', P),
    fixture(P, [ ':- module(ma_mod, [q/1, r/2, lit/0, tr/1, hq/1, mt/1]).',
                 ':- meta_predicate q(0), r(?, ^), tr(0).',
                 ':- module_transparent mt/1.',
                 'q(G) :- \\+ \\+ ( numbervars(G, 0, _), print(q(G)) ), nl.',
                 'r(T, G) :- \\+ \\+ ( numbervars(T-G, 0, _), print(r(T, G)) ), nl.',
                 'lit :- q(lit), r(t, lit2), call(q, lit3), G = q(lit5), call(G).',
                 'tr(G) :- q(G), q(inner).',
                 'hq(X) :- q(X).',
                 'mt(_) :- q(inner_mt).',
                 ':- q(at_load).',
                 ':- findall(x, q(at_load2), _).' ]).
%% three files in a directory, a fourth in one below it
fixtures(absolute_file_name, Sandbox) :- !,
    shl(['mkdir -p ', Sandbox, '/d1/sub']),
    atom_concat(Sandbox, '/d1/a.pl', A), fixture(A, ['a.']),
    atom_concat(Sandbox, '/d1/b.txt', B), fixture(B, ['b']),
    atom_concat(Sandbox, '/d1/sub/c.pl', C), fixture(C, ['c.']).
%% the same names beside the sandbox, beside sub/ and beside other/, so that
%% where a load looked is told by which file it read (`lp/2'), sub/dir a
%% directory where a file is named, and sym a link to sub/deeper, which a
%% file's absolute name keeps
fixtures(load_paths, Sandbox) :- !,
    shl(['mkdir -p ', Sandbox, '/sub/deeper ', Sandbox, '/sub/dir ', Sandbox, '/other']),
    forall(lp(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )),
    shl(['cd ', Sandbox, ' && ln -s sub/deeper sym']).
%% the files an include reads, beside the file that names them and below it
%% (`ic/2'), an a.pl beside the sandbox that a load beside sub/m.pl must not
%% take, and sub/dir a directory where a file is named
fixtures(include, Sandbox) :- !,
    shl(['mkdir -p ', Sandbox, '/sub/deep ', Sandbox, '/sub/dir']),
    forall(ic(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% the files the expansion case consults (`xf/2'): one an expansion ends,
%% one an `end_of_file' it holds ends, one that includes another, one a
%% ball ends for each hook, and one that includes a file in sub/
fixtures(expand, Sandbox) :- !,
    shl(['mkdir -p ', Sandbox, '/sub']),
    forall(xf(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% the files a load directive reads, and the ones they read (`nest/2')
fixtures(nested_load, Sandbox) :- !,
    shl(['mkdir -p ', Sandbox, '/sub']),
    forall(nest(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% a file for each thing a read may or may not define (`sf/2')
fixtures(source_files, Sandbox) :- !,
    forall(sf(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% files that will not load whole, each a syntax error swipl places and
%% words: a parse error on a clause's first line and on a later one, what
%% the raw read refuses (a quoted item or a block comment open at the end,
%% `0'' or a radix quote at the end, no full stop before the end, a full
%% stop alone), with and without a newline at the end
fixtures(syntax_load, Sandbox) :- !,
    forall(member(F-Lines,
                  [ 's1.pl'-[ 's1a(1).', 's1b(2) c.', 's1d(f(,)).', 's1e([1,2).', 's1f :- .',
                              's1g(x', '  y).', 's1h(1,', '   2 3).', 's1j([a|b|c]).',
                              's1k(- - -).', 's1l :- :- m.', 's1n("abc\\q").',
                              's1o(0''\\q).', 's1p({a).', 's1q(a)).', 's1r(1).', '  )foo.',
                              '/* c1 */ s1s(2) c.', 's1t(2,', ' /* x', ' y */ 3 4).',
                              's1u(a :- b :- c).', 's1v(a = = b).', 's1w(''\\x'').',
                              's1x(''\\u12'').', 's1y(1.0e400).', 's1z(1.0NaN).', 's1zz(2).' ],
                    's2.pl'-[ 's2a(1).', '/* unterminated', 's2b(2).' ],
                    's3.pl'-[ 's3a(1).', 's3b(''abc).', 's3c(3).' ],
                    's4.pl'-[ 's4a(1).', '. ', 's4b(2).', ' x :- ', '  y,', '  z w.', 's4c(3).' ],
                    's7.pl'-[ 's7a(1).', 's7b(2) /* open', 's7c.' ],
                    's8.pl'-[ ':- set_prolog_flag(double_quotes, codes).', 's8a(1).', '  x :- "abc' ],
                    's10.pl'-[ 's10a(1).', '  x :- 0''' ],
                    's11.pl'-[ 's11a(1).', '  x :- 16''' ],
                    's12.pl'-[ 's12a(1).', 'c(3) d % x' ],
                    's13.pl'-[ 's13a(1).', 'c(3) d', '' ],
                    's14.pl'-[ 's14a(1).', '', '  /* c' ] ]),
           ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )),
    %% and three whose last line has no newline
    forall(member(F-Text, [ 's5.pl'-"s5a(1).\nc(3) d", 's6.pl'-"s6a(1).\nc(3)",
                            's9.pl'-"s9a(1).\n  x :- 0'" ]),
           ( atomic_list_concat([Sandbox, '/', F], P), write_file_from_codes(P, Text) )).
%% a file whose single-sided rules stand on both sides of a load directive,
%% the file it loads, and one whose directive says what no rule matched
%% the modules whose predicates listing/1 writes with their names, lsn of
%% one predicate for the listing of a module's own
fixtures(listing_spec, Sandbox) :- !,
    atom_concat(Sandbox, '/lsm.pl', M),
    fixture(M, [':- module(lsm, [mp/1, md/1]).', ':- dynamic md/1.',
                'mp(1).', 'mp(2) :- md(2).']),
    atom_concat(Sandbox, '/lsn.pl', N),
    fixture(N, [':- module(lsn, [np/1]).', 'np(1).']).
%% the module whose meta specs listing/1 writes with its name, and whose
%% predicates' own meta calls take the module their transparency says (3.48.2)
fixtures(listing_meta, Sandbox) :- !,
    atom_concat(Sandbox, '/lmq.pl', M),
    fixture(M, [':- module(lmq, [lmq_p/1, lmq_s/1, lx_p/1, lx_t/1, lx_b/1, lx_c/1, lx_a/1, lx_d/1, lx_e/1]).',
                ':- meta_predicate lmq_p(0), lmq_s(+).',
                'lmq_p(A) :- call(A).', 'lmq_s(_).',
                ':- meta_predicate lx_show(0).', 'lx_show(A) :- print(A), nl.',
                ':- meta_predicate lx_p(0).', 'lx_p(_) :- lx_show(here).',
                ':- module_transparent lx_t/1.', 'lx_t(_) :- lx_show(here).',
                ':- module_transparent lx_b/1.', ':- meta_predicate lx_b(0).', 'lx_b(_) :- lx_show(here).',
                ':- meta_predicate lx_c(?).', 'lx_c(_) :- lx_show(here).',
                ':- module_transparent lx_a/1.', ':- meta_predicate lx_a(?).', 'lx_a(_) :- lx_show(here).',
                ':- meta_predicate lx_d(?).', ':- module_transparent lx_d/1.', 'lx_d(_) :- lx_show(here).',
                ':- meta_predicate lx_e(0).', ':- module_transparent lx_e/1.', 'lx_e(_) :- lx_show(here).']).
%% a module of the program's; a multifile predicate's two files; a file read
%% again in each of its versions (pc.v2.pl moves the first clause down,
%% pc.v3.pl defines it no more), which the case renames in its place; and
%% a file the case includes
%% five files to consult, one a fact (3.48.0)
fixtures(user_view, Sandbox) :- !,
    forall(member(N, [1, 2, 3, 4, 5]),
           ( atomic_list_concat([Sandbox, '/uv', N, '.pl'], P),
             atomic_list_concat([uv, N, '(', N, ').'], Fact),
             fixture(P, [Fact]) )).
fixtures(predicate_property, Sandbox) :- !,
    forall(member(F-Lines,
                  [ 'ppm.pl'-[':- module(ppm, [ppm_a/1, ppm_g//0]).', ':- meta_predicate ppm_a(0).',
                              'ppm_a(G) :- call(G).', 'ppm_g --> [x], ppm_h.', 'ppm_h --> [y].'],
                    'pa.pl'-[':- multifile pm/1.', ':- dynamic pm/1.', 'pm(a1).', 'pm(a2).'],
                    'pb.pl'-[':- multifile pm/1.', ':- dynamic pm/1.', 'pm(b1).'],
                    'pc.pl'-['pc(1).', 'pc(2).'],
                    'pc.v2.pl'-['', '', '', 'pc(1).'],
                    'pc.v3.pl'-['px(1).'],
                    'pinc.pl'-['', 'pi_inc(1).', 'pi_inc(2).'] ]),
           ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
fixtures(vendored, Sandbox) :- !,
    forall(member(F-Lines, [ 'vs.pl'-['vs(a) => true.', ':- ensure_loaded(vsub).', 'vs(b) => true.'],
                             'vsub.pl'-['vsub(x) => true.'],
                             'vs2.pl'-[':- catch(vs(z), E, print_message(error, E)).'] ]),
           ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% a module whose own goal_expansion/2 rewrites its clauses, and one whose
%% clause the program's hook rewrites (3.49.1)
fixtures(expand_module, Sandbox) :- !,
    forall(member(F-Lines,
                  [ 'xm.pl'-[':- module(xm, [xm_t/0, xm_body/1]).',
                             'goal_expansion(xfoo(X), xbar(X)).',
                             'xbar(X) :- X > 0, format("xbar ~w~n", [X]).',
                             'xm_t :- xfoo(1), \\+ xfoo(0).',
                             'xm_body(B) :- clause(xm_t, B).'],
                    'xu.pl'-[':- module(xu, [xu_t/0, xu_body/1]).',
                             'xu_t :- ufoo(2).',
                             'xu_body(B) :- clause(xu_t, B).'] ]),
           ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% the clauses whose operators clash, stay with an operand missing or want
%% their brackets, for a load's place and a stream's read of each (3.62.0)
fixtures(op_reduce, Sandbox) :- !,
    atom_concat(Sandbox, '/o1.pl', P),
    fixture(P, [ ':- op(700, xfy, =>).', ':- op(700, yfx, <=).', ':- op(200, xfx, xx).',
                 ':- op(200, yfx, vv).', ':- op(1150, fx, zz).',
                 'o1a(1).', 'o1b :- a = b = c.', 'o1c :- a = b = c = d.', 'o1d :- a :- b.',
                 'o1e(a = b = c = d).', 'o1f([x, a = b = c]).', 'o1g :- x, a = b = c, y.',
                 'o1h :- a = b,', '       c = d = e.', 'o1i :- a , .', 'o1j :- a ; .', 'o1k :- a + .',
                 'o1l :- a = b + .', 'o1m(a , ).', 'o1n([a , ]).',
                 'o1o :- X == dynamic -> a ; b.', 'o1p :- _ == (dynamic) -> a ; b.',
                 'o1q :- X = \\+ = Y.', 'o1r :- _ = - , a.', 'o1s :- X = zz , Y.',
                 'o1t(a => b <= c).', 'o1u(a <= b => c).', 'o1v(1 xx 2 xx 3).', 'o1w(1 xx 2 vv 3).',
                 'o1x(a = \\+ b = c).', 'o1y(- = a, \\+ =).',
                 '  o1z :- a,', '    b = c = d = e,', '    f.',
                 %% a clash where a term was wanted, and the clause after it
                 'o1za :- a = b , c = d = .', 'o1zb :- a + .',
                 %% what reads, for its positions: xfy against yfx, a prefix
                 %% operator's atom and the infix name it takes for an operand
                 'o1zc(a => b <= c => d, 1 xx 2 vv 3 vv 4, - a vv b).',
                 'o1zd(\\+ = , - = \\+, [- , \\+ - , \\+ = | zz], {- - = a}).',
                 'o1ze :- _ = \\+ , \\+ a = b , - - c.',
                 % a prefix operator waiting for its operand at the clause's
                 % end inside a bracket: the full stop is no term
                 'o1zf :- f(a = \\+ .',
                 'o1zg([a, - .',
                 'o1zh :- ( a , dynamic .',
                 'o1zz(2).' ]).
%% a FIFO a case reads and a writer for each, which waits for the reader's
%% open (3.64.5): its bytes as printf(1)'s format writes them, the writer
%% given twenty seconds and nothing to say, so that a run that never opens
%% one leaves no process waiting for ever
fixtures(fifo_read, Sandbox) :- !,
    forall(member(Name-Bytes,
                  [ plain-'x.\\ny.\\nzz.\\n', bom8-'\\357\\273\\277x.\\n', two-'a.', one-'a',
                    empty-'', le_bom-'\\377\\376x\\000.\\000\\n\\000',
                    le_nobom-'\\376\\000.\\000\\n\\000', be_bom-'\\376\\377\\000x\\000.\\000\\n',
                    chars-'ab', nobom-'x.\\ny.\\n' ]),
           shl(['cd ', Sandbox, ' && mkfifo ', Name, ' && ( timeout 20 sh -c "printf ''', Bytes,
                ''' > ', Name, '" > /dev/null 2>&1 & )'])).
%% a file and the versions the case renames in its place, each another kind
%% of clause for one predicate (`sm/2')
fixtures(ssu_mixed, Sandbox) :- !,
    forall(sm(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% the files the style_check case consults (`sc/2'): one whose directives
%% turn each style off and on between the clauses each warns of, one that
%% includes a file turning singleton off, and one that consults a file
%% turning it off, whose own clauses after it are warned of again
fixtures(style_check, Sandbox) :- !,
    forall(sc(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% the files the source records case loads (`srec/2'): one that declares
%% each kind, includes one, loads a module, a file of goals and an empty
%% one, and one whose next version the case renames in its place
fixtures(source_records, Sandbox) :- !,
    forall(srec(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% the files the case's reads consult (3.78.13): one whose directive calls
%% the case's rules while the case's own read is under way, one that gives
%% a multifile predicate a rule after the case's file has given it its last
%% clause, and a module a use_module/1 directive loads, whose directive
%% asserts a rule for a predicate the case's file is giving rules
fixtures(ssu_read, Sandbox) :- !,
    atom_concat(Sandbox, '/nest.pl', N),
    fixture(N, [':- t(p(3)), t(p(6)).']),
    atom_concat(Sandbox, '/inner.pl', I),
    fixture(I, [':- module(inner, []).', ':- assertz(user:(ip(5) => true)).',
                ':- user:t(user:ip(9)).']),
    atom_concat(Sandbox, '/plainq.pl', Q),
    fixture(Q, [':- t(eq(8)).']),
    atom_concat(Sandbox, '/mfb.pl', B),
    fixture(B, [':- multifile r/1.', 'r(2) => true.', ':- t(r(2)), t(r(8)).']).
%% each file of rules and the version the case renames in its place (`sr/2')
fixtures(ssu_reread, Sandbox) :- !,
    forall(sr(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% the modules whose operators the case asks, and the plain files two of them
%% load (`mo/2')
fixtures(module_file_ops, Sandbox) :- !,
    forall(mo(F, Lines), ( atomic_list_concat([Sandbox, '/', F], P), fixture(P, Lines) )).
%% what the case's term_expansion/2 is asked, in a file of its own
fixtures(expand_lists, Sandbox) :- !,
    atom_concat(Sandbox, '/xl.pl', P),
    fixture(P, [ 'term_expansion(a1, [b1|foo]).', 'term_expansion(a2, [b2, [c2|foo]]).',
                 'term_expansion(a3, [b3|foo(1)]).', 'term_expansion(a4, [b4, [c4|x]]).',
                 'term_expansion(a5, [b5, [c5], [[d5]]]).', 'term_expansion(a6, [b6, []]).',
                 'a1.', 'a2.', 'a3.', 'a4.', 'a5.', 'a6.' ]).
fixtures(_, _).

mo('g1_m.pl', [':- module(g1_m, [g/1]).', ':- op(800, xfx, =>).', ':- op(800, xfx, =>).', 'g(1).']).
mo('g2_m.pl', [':- module(g2_m, [g2/1]).', ':- op(500, yfx, [mod, rdiv, mod]).', ':- op(0, xfx, is).',
               ':- op(500, xfx, is).', ':- op(200, fy, dynamic), true.',
               ':- forall(member(X, [(discontiguous), (initialization)]), op(300, fy, X)).',
               'g2(X) :- X = (a is b).']).
mo('c2_m.pl', [':- module(c2_m, [mt/1]).', ':- ensure_loaded(c2_o).', 'mt(X) :- X = (a => b * c).']).
mo('c2_o.pl', [':- op(500, xfx, =>).', ':- op(500, xfx, is).']).
mo('c3_m.pl', [':- module(c3_m, [mt3/1]).', ':- op(500, xfx, =>).', ':- ensure_loaded(c3_p).', 'mt3(X) :- pp3(X).']).
mo('c3_p.pl', ['pp3(X) :- X = (a => b is c).']).
mo('d1_m.pl', [':- module(d1_m, [mtd/1]).', ':- op(300, xfx, =>).',
               ':- X = (a=>b*c), writeq(X), nl, print(X), nl.', ':- writeq(f((a=>b))), nl.',
               ':- term_to_atom(X, \'a=>b*c\'), write_canonical(X), nl, term_to_atom((a=>b*c), A), writeq(A), nl.',
               'mtd(X) :- X = (a=>b*c).']).

ow('ld.pl', ['select(mine, x, y).']).
ow('v1.pl', ['append(own, own, [k]).', 'last(_, own).', 'nextto(own, _, _).', 'q(1).']).
ow('v2.pl', ['q(2).', 'last(_, own2).']).
ow('v3.pl', ['append(own3, own3, [k]).', 'last(_, own3).', 'nextto(own3, _, _).', 'q(3).']).
ow('v4.pl', ['q(4).']).

%% ssu_reread's files (3.78.13): a rule asserted between two reads, a rule
%% the second read places past every clause it holds, and a module file's
%% rules for a predicate another file gave its last clause
sr('g.pl', [':- dynamic gp/1.', 'gp(1) => true.']).
sr('g.v2.pl', [':- dynamic gp/1.', 'gp(1) => true.', ':- t(gp(9)).', 'gp(2) => true.',
               ':- t(gp(2)), t(gp(8)).']).
sr('h.pl', [':- dynamic hp/1.', 'hp(1) => true.']).
sr('h.v2.pl', [':- dynamic hp/1.', 'hp(1) => true.', 'hp(5) => true.',
               ':- initialization(t(hp(9)), now).', 'hp(7) => true.', ':- t(hp(7)), t(hp(8)).']).
sr('ma.pl', [':- multifile mr/1.', 'mr(1) => true.']).
sr('mb.pl', [':- module(mb, []).', ':- multifile user:mr/1.', 'user:mr(2) => true.']).
sr('mb.v2.pl', [':- module(mb, []).', ':- multifile user:mr/1.', 'user:mr(2) => true.',
                'user:mr(3) => true.']).

%% each style's warning, then the style off, then on again: the reader's
%% singletons and the compiler's (singleton), a test (no_effect), the
%% not-together warning (discontiguous) and var_branches, off at the start
sc('sc_w.pl', [ 'p1(X) :- true.', 'p2(_A, _A).', 'p3 :- X == Y, print(X-Y).',
                'p4 :- ( true ; X = 1 ), print(X).', 'd1.', 'd2.', 'd1 :- true.',
                ':- style_check(-singleton).',
                'q1(X) :- true.', 'q2(_A, _A).', 'q5 :- ( Z = 1 ; true ).',
                ':- style_check(-no_effect).', 'q3 :- X == Y, print(X-Y).',
                ':- style_check(+var_branches).', 'q4 :- ( true ; X = 1 ), print(X).',
                ':- style_check(-discontiguous).', 'e1.', 'e2.', 'e1 :- true.',
                ':- style_check([+singleton, +no_effect, +discontiguous, -var_branches]).',
                'r1(X) :- true.', 'r3 :- X == Y, print(X-Y).', 'r4 :- ( true ; X = 1 ), print(X).',
                %% no_effect alone off: the clause counted, its test unsaid
                ':- style_check(-no_effect).', 'r5 :- X == Y, print(X-Y).', ':- style_check(+no_effect).',
                'f1.', 'f2.', 'f1 :- true.' ]).
%% an include's style_check is its includer's, to the includer's end
sc('sc_inc.pl', [':- include(sc_incl).', 'i1(X) :- true.']).
sc('sc_incl.pl', [':- style_check(-singleton).', 'i0(X) :- true.']).
%% a consulted file's is its own, put back when its read ends
sc('sc_nest.pl', [':- consult(sc_inner).', 'n1(X) :- true.']).
sc('sc_inner.pl', [':- style_check(-singleton).', 'n0(X) :- true.']).

%% a predicate's clauses, then rules in their place, then clauses with a rule
%% after them, then a rule with a clause after it
sm('sw.pl', ['sp(1).', 'sp(2).']).
sm('sw.v2.pl', ['sp(X) => X = rule.']).
sm('sw.v3.pl', ['sp(3).', 'sp(X) => X = 4.']).
sm('sw.v4.pl', ['sp(X) => X = again.', 'sp(5).']).

%% a predicate of each kind a read registers and of each it does not, a
%% multifile one whose clauses stand in two files with a load between them,
%% a declaration after a clause, what a goal declares and asserts as the
%% file loads, an included file's, a module's, a file of goals alone and an
%% empty one; and a file read again with one predicate less and one more
srec('sr_a.pl', [ ':- dynamic sa_dyn/1.', ':- discontiguous sa_dis/1.', ':- multifile sa_mf/1.',
                  ':- dynamic sa_mf/1.',
                  ':- meta_predicate sa_meta(0).', ':- public sa_pub/1.',
                  ':- module_transparent sa_mt/1.', ':- thread_local sa_tl/1.',
                  ':- volatile sa_vol/1.',
                  'sa_mf(a1).', ':- ensure_loaded(sr_b).', 'sa_mf(a2).',
                  'sa_c(1).', 'sa_late(1).', ':- dynamic sa_late/1.',
                  ':- assertz(sa_asserted(1)).', ':- call(dynamic(sa_cdyn/1)).',
                  ':- G = discontiguous(sa_cdis/1), G.',
                  ':- include(sr_inc).', ':- use_module(sr_mod).',
                  ':- ensure_loaded(sr_goals).', ':- ensure_loaded(sr_empty).',
                  'sa_last(1).' ]).
srec('sr_b.pl', [':- multifile sa_mf/1.', 'sa_mf(b).', 'sb_p(1).', ':- multifile sb_none/1.']).
srec('sr_inc.pl', ['si_p(1).', 'si_q(1).']).
srec('sr_mod.pl', [':- module(sr_mod, [sm_a/1]).', 'sm_a(1).', 'sm_b(1).', ':- dynamic sm_c/1.']).
srec('sr_goals.pl', [':- true.', ':- X = 1, X == 1.']).
srec('sr_empty.pl', []).
%% a file whose first line loads another, which begins after it
srec('sr_outer.pl', [':- ensure_loaded(sr_inner).', 'so_p(1).']).
srec('sr_inner.pl', ['sx_p(1).']).
srec('sr_emod.pl', [':- module(sr_emod, []).']).
%% a file that asks for the list as it is read, and a file of goals alone it
%% loads, which asks too
srec('sr_q.pl', [':- files(q_first).', ':- ensure_loaded(sr_qg).', ':- files(q_after_qg).',
                 'sq_p(1).', ':- files(q_after_clause).']).
srec('sr_qg.pl', [':- files(qg_in).']).
%% a file of goals alone, and the version the case renames in its place,
%% which defines something; and a file that gives the message hook a clause
srec('sr_g2.pl', [':- true.']).
srec('sr_g2.v2.pl', ['sg2_p(1).']).
srec('sr_h.pl', ['prolog:message(sr_msg) --> [hello].']).
%% a second file that gives the message hook a clause: the hook's files are
%% its clauses', both of them, where its first registration is one
srec('sr_h2.pl', ['prolog:message(sr_msg2) --> [two].']).
srec('sr_rc.pl', ['rc_a(1).', 'rc_b(1).']).
srec('sr_rc.v2.pl', ['rc_a(2).', 'rc_c(1).']).
%% a file that declares what another file defined, what was only called
%% and something new; and a file read again in another order, one more
srec('sr_d1.pl', [':- multifile sd_m/1.', ':- dynamic sd_d/1.', 'sd_c(1).', 'sd_k :- sd_only.']).
srec('sr_d2.pl', [':- dynamic sd_m/1.', ':- multifile sd_d/1.', ':- discontiguous sd_c/1.',
                  ':- meta_predicate sd_c(0).', ':- dynamic sd_only/0.', ':- dynamic sd_new/1.']).
srec('sr_ro.pl', [':- dynamic ro1/1.', ':- dynamic ro2/1.', ':- multifile ro3/1.']).
srec('sr_ro.v2.pl', [':- multifile ro3/1.', ':- dynamic ro2/1.', ':- dynamic ro1/1.',
                     ':- dynamic ro4/1.']).

%% what makes a file read once a source file, as swipl's, and what leaves it
%% none, so that the next load reads it again: each file says so as it is read
sf('g.pl', [':- writeln(g_read).']).
sf('c.pl', [':- writeln(c_read).', 'c(1).']).
sf('dcg.pl', [':- writeln(dcg_read).', 'a --> [x].']).
sf('d.pl', [':- writeln(d_read).', ':- dynamic(d/1).']).
sf('dc.pl', [':- writeln(dc_read).', ':- discontiguous(dc/1).']).
sf('mf.pl', [':- writeln(mf_read).', ':- multifile(mf/1).']).
sf('mp.pl', [':- writeln(mp_read).', ':- meta_predicate(mp(0)).']).
sf('m.pl', [':- module(mm, []).', ':- writeln(m_read).']).
sf('i.pl', [':- writeln(i_read).', ':- initialization(true).']).
sf('nw.pl', [':- writeln(nw_read).', ':- initialization(true, now).']).
sf('empty.pl', []).
sf('e.pl', [':- writeln(e_read).', ':- include(empty).']).
sf('en.pl', [':- writeln(en_read).', ':- include(no_such_file).']).
sf('l.pl', [':- writeln(l_read).', ':- use_module(library(lists)).']).
sf('op.pl', [':- writeln(op_read).', ':- op(700, xfx, ===>).']).
sf('fl.pl', [':- writeln(fl_read).', ':- set_prolog_flag(double_quotes, codes).']).
sf('as.pl', [':- writeln(as_read).', ':- assertz(as(1)).']).
sf('tl.pl', [':- writeln(tl_read).', ':- thread_local(tl/1).']).
sf('pb.pl', [':- writeln(pb_read).', ':- public(pb/1).']).
sf('f.pl', [':- writeln(f_read).', 'f(1).', ':- include(no_such_file).']).
sf('nf.pl', [':- writeln(nf_read).', ':- include(no_such_file).', 'nf(1).']).
sf('nb.pl', [':- writeln(nb_read).', ':- throw(my_ball).', 'nb(1).']).
sf('lg.pl', [':- writeln(lg_read).', ':- ensure_loaded(g).']).
sf('lc.pl', [':- writeln(lc_read).', ':- ensure_loaded(c).']).
sf('sf.pl', [':- writeln(sf_read).', ':- ensure_loaded(sf).']).
sf('lm.pl', [':- writeln(lm_read).', ':- ensure_loaded(no_such_file).']).
sf('g3.pl', [':- writeln(g3_read).']).
sf('lg2.pl', [':- writeln(lg2_read).', ':- ensure_loaded(g3).']).
sf('g5.pl', [':- writeln(g5_read).']).
sf('lk.pl', [':- writeln(lk_read).', ':- consult(g5).']).
sf('g6.pl', [':- writeln(g6_read).']).
sf('ll.pl', [':- writeln(ll_read).', ':- load_files(g6, [if(not_loaded)]).']).
sf('g7.pl', [':- writeln(g7_read).']).
sf('c7.pl', [':- writeln(c7_read).', 'c7(1).']).
sf('le.pl', [':- writeln(le_read).', ':- use_module(library(error)).']).
sf('cg.pl', [':- writeln(cg_read).']).
sf('cl.pl', [':- writeln(cl_read).']).
sf('sc.pl', [':- writeln(sc_read).', ':- ensure_loaded(sc).']).
sf('sr.pl', [':- writeln(sr_read).',
             ':- ( nb_current(sr_once, _) -> true ; nb_setval(sr_once, 1), throw(stop) ).',
             ':- ensure_loaded(sr).']).

nest('oe.pl', [':- writeln(oe1).', ':- ensure_loaded(sub/ia).', ':- writeln(oe2).', 'oe(1).']).
nest('sub/ia.pl', [':- writeln(ia1).', ':- include(nope).', ':- writeln(ia2).', 'ia(1).']).
nest('om.pl', [':- writeln(om1).', ':- use_module(sub/ma).', ':- writeln(om2).', 'om(1).']).
nest('sub/ma.pl', [':- module(ma, [ma/1]).', ':- writeln(ma1).', ':- include(nope).', 'ma(1).']).
nest('oi.pl', [':- writeln(oi1).', ':- ensure_loaded(sub/ii).', ':- writeln(oi2).']).
nest('sub/ii.pl', [':- writeln(ii1).', ':- initialization(writeln(ii_init)).', ':- writeln(ii2).',
                 'ii(1).']).
nest('ob.pl', [':- writeln(ob1).', ':- ensure_loaded(sub/ib).', ':- writeln(ob2).', 'ob(1).']).
nest('sub/ib.pl', [':- writeln(ib1).', ':- throw(my_ball).', ':- writeln(ib2).', 'ib(1).']).
nest('obl.pl', [':- writeln(obl1).', ':- ensure_loaded([sub/ib, sub/ok2]).', ':- writeln(obl2).',
                'obl(1).']).
nest('sub/ok2.pl', ['ok2(1).', ':- writeln(ok2_read).']).
nest('ol.pl', [':- writeln(ol1).', ':- ensure_loaded([sub/ia, sub/ok]).', ':- writeln(ol2).']).
nest('sub/ok.pl', ['ok(1).', ':- writeln(ok_read).']).
nest('od.pl', [':- writeln(od1).', ':- ensure_loaded(sub/mid).', ':- writeln(od2).', 'od(1).']).
nest('sub/mid.pl', [':- writeln(mid1).', ':- ensure_loaded(inner).', ':- writeln(mid2).', 'mid(1).']).
nest('sub/inner.pl', [':- writeln(inner1).', ':- include(nope).', 'inner(1).']).
nest('oa.pl', [':- ensure_loaded(sub/ok).', ':- ensure_loaded(sub/ia).', ':- writeln(oa_end).']).
nest('f.pl', [':- writeln(f1).', ':- include(nope).', 'f(1).']).

%% swipl warns of a predicate's clauses an include splits, which cocolog does
%% not yet: the files declare them discontiguous
ic('a.pl', ['wrong_a.']).
ic('sub/m.pl', [':- discontiguous p/1.', ':- discontiguous q/1.', 'p(0).',
                ':- include(a).', 'p(9).',
                ':- if(fail).', ':- include(nope_skipped).', 'skipped.', ':- endif.',
                ':- source_location(F, L), format("m at ~w:~w~n", [F, L]).',
                ':- initialization(writeln(init_m)).']).
ic('sub/a.pl', ['p(1).', ':- source_location(F, L), format("a at ~w:~w~n", [F, L]).',
                ':- include(deep/b).', 'p(2).', ':- initialization(writeln(init_a)).',
                ':- initialization(fail).', ':- fail.', 'q(a).']).
ic('sub/deep/b.pl', ['p(3).', ':- source_location(F, L), format("b at ~w:~w~n", [F, L]).',
                     'q(b).']).
ic('e1.pl', ['r1(0).', ':- include(nope).', 'r1(1).']).
ic('e2.pl', ['r2(0).', ':- include(_).', 'r2(1).']).
ic('e3.pl', ['r3(0).', ':- include([sub/x1, sub/x2]).', 'r3(1).']).
ic('e5.pl', ['r5(0).', ':- include(sub/dir).', 'r5(1).']).
ic('e6.pl', ['r6(0).', ':- include(123).', 'r6(1).']).
ic('e7.pl', ['r7(0).', ':- include([]).', 'r7(1).']).
ic('e8.pl', ['r8(0).', ':- include([a]).', 'r8(1).']).
ic('e9.pl', ['r9(0).', ':- include([0''a]).', 'r9(1).']).
ic('sub/x1.pl', ['x1.']).
ic('sub/x2.pl', ['x2.']).

xf('stop.pl', ['stop_here.', 'never_read.']).
xf('lit.pl', ['l(1).', 'end_of_file.', 'l(2).']).
xf('withinc.pl', ['w(1).', 'w(2).', ':- include(inc).']).
xf('inc.pl', ['i(1).', 'i(2).']).
xf('toss.pl', ['toss.', 'after_toss.']).
xf('gt1.pl', [':- gtoss.', 'gt1b.']).
xf('gt2.pl', ['g2 :- gtoss.', 'gt2b.']).
xf('withsub.pl', ['ws(1).', ':- include(sub/inc2).']).
xf('sub/inc2.pl', ['ictx.',
                       ':- prolog_load_context(source, S), file_base_name(S, B), prolog_load_context(directory, D), file_base_name(D, DB), prolog_load_context(term_position, P), assertz(seen(dsrc(B, DB, P))).']).

lp('both.pl', ['both_cwd.']).
lp('g1.pl', ['g1.']).
lp('g2.pl', ['g2.']).
lp('h7.pl', ['h7_cwd.']).
lp('q1.pl', ['q1.']).
lp('twin.pl', ['twin_cwd.']).
lp(x, ['x_noext.']).
lp('x.pl', ['x_pl.']).
lp('y.prolog', ['y_prolog.']).
lp('ex.pl', [':- ensure_loaded([g1|g2x]).',
             ':- throw(error(existence_error(file, foo), context(system:foo/0, not_a_directory(\'/x\')))).',
             ':- throw(error(permission_error(import_into(user), procedure, foo/1), context(system:foo/0, already_from(lists)))).',
             'ex_done.']).
lp('sub/deeper/n4.pl', [':- source_location(F, L), format("n4 at ~w:~w~n", [F, L]).', 'n4.']).
lp('other/b.pl', [':- ensure_loaded(twin).']).
lp('other/twin.pl', ['twin_other.']).
lp('sub/both.pl', ['both_sub.']).
lp('sub/h7.pl', ['h7_sub.']).
lp('sub/n1.pl', ['n1.', ':- ensure_loaded(deeper/n2).']).
lp('sub/n3.pl', ['n3_sub.']).
lp('sub/twin.pl', ['twin_sub.']).
lp('sub/deeper/n2.pl', ['n2.', ':- ensure_loaded(n3).']).
lp('sub/deeper/n3.pl', ['n3_deeper.']).
lp('sub/main.pl', ['sub_main.', ':- ensure_loaded(both).', ':- ensure_loaded(n1).',
                   ':- ensure_loaded(twin).',
                   ':- source_location(F, L), format("main at ~w:~w~n", [F, L]).',
                   ':- initialization(ensure_loaded(h7)).']).
lp('sub/errs.pl', [':- ensure_loaded([g1, nope1, g2]).', ':- use_module(123).',
                   ':- ensure_loaded(dir).', ':- use_module(f(x)).', ':- [g1, nope2].',
                   ':- load_files([g2, 77], []).', ':- use_module(1.5).',
                   ':- source_location(F, L), format("errs at ~w:~w~n", [F, L]).',
                   'errs_done.']).

%% WHAT A CASE NEEDS THAT A BOX MAY NOT HAVE, the case skipped by name where
%% it is missing, as test/library.pl skips hoot. module_context needs the
%% md5 fixture; a fixture that would not build, on a box that has what it
%% takes, is red with its compiler's words.
unready(module_context, Why) :- !,
    md5_fixture(R),
    (   R = missing(Why)
    ->  true
    ;   R = failed(Log)
    ->  check('module_context: the md5 fixture builds', Log, built),
        Why = 'its fixture would not build'
    ).

%% THE md5 FIXTURE (3.0.2): a loadable module named md5, built from
%% test/md5.cicili as test/library.pl builds hoot -- Cicili with --release,
%% then the one compiler with -O3 -- once a run, kept in a scratch directory
%% of its own until the run ends. built(So), missing(Why) or failed(Log).
md5_fixture(R) :- nb_current(files_md5, R), !.
md5_fixture(R) :- md5_build(R), nb_setval(files_md5, R).

md5_build(R) :-
    ( getenv('CICILI', Cicili) -> true ; getenv('HOME', Home), atom_concat(Home, '/cicili', Cicili) ),
    atom_concat(Cicili, '/cicili.lisp', Lisp),
    ( exists_file('tools/cc/cc') -> Cc = 'tools/cc/cc' ; Cc = clang ),
    sh_join(['command -v ', Cc, ' >/dev/null 2>&1 || test -x ', Cc], HaveCc),
    (   \+ ( sh_exit('command -v sbcl >/dev/null 2>&1', 0), exists_file(Lisp) )
    ->  R = missing('no sbcl or no CICILI checkout for the md5 fixture')
    ;   \+ sh_exit(HaveCc, 0)
    ->  R = missing('no C compiler for the md5 fixture')
    ;   scratch(D),
        working_directory(Root, Root),
        %% Cicili takes the directory it starts in as where its own library
        %% lives, so it runs from its checkout with the target named
        %% absolutely, and writes test/md5.c beside the target
        shl(['rm -f test/md5.c && cd ', Cicili, ' && sbcl --script cicili.lisp --release ', Root,
             '/test/md5.cicili > ', D, '/transpile.log 2>&1 || true']),
        atom_concat(D, '/md5.so', So),
        sh_join([Cc, ' -shared -fPIC -O3 -o ', So, ' test/md5.c > ', D, '/cc.log 2>&1'], Build),
        (   sh_exit(Build, 0)
        ->  R = built(So)
        ;   atom_concat(D, '/cc.log', Log), read_file_to_codes(Log, Cs), atom_codes(Why, Cs),
            atomic_list_concat([Why, ' (the transpile: ', D, '/transpile.log)'], Said),
            R = failed(Said)
        )
    ).

ro('s1.pl', [':- dynamic s1/1.', 's1(1).', 's1(2).']).
ro('s1.v2.pl', [':- dynamic s1/1.', 's1(3).', 's1(4).']).
ro('s2.pl', [':- dynamic s2/1.', 's2(1).', 's2(2).']).
ro('s2.v2.pl', [':- dynamic s2/1.', 's2(3).', 's2(4).']).
ro('s3.pl', [':- dynamic s3/1.', 's3(1).', 's3(2).']).
ro('s3.v2.pl', [':- dynamic s3/1.', 's3(1).', 's3(2).', 's3(3).']).
ro('s4.pl', [':- dynamic s4/1.', 's4(1).', 's4(2).']).
ro('s4.v2.pl', [':- dynamic s4/1.', 's4(0).', 's4(1).', 's4(2).']).
ro('s5.pl', [':- dynamic s5/1.', 's5(1).', 's5(2).', 's5(3).']).
ro('s5.v2.pl', [':- dynamic s5/1.', 's5(2).']).
ro('s6.pl', [':- dynamic s6/1.', 's6(1).', 's6(2).']).
ro('s6.v2.pl', [':- dynamic s6/1.', 's6(2).', 's6(1).']).
ro('s7.pl', [':- dynamic s7/1.', 's7(1).']).
ro('s7.v2.pl', [':- dynamic s7/1.', 's7(1).', 's7(2).']).
ro('s7.v3.pl', [':- dynamic s7/1.', 's7(3).']).
ro('s8.pl', [':- dynamic s8/1.', 's8(1).', 's8(2).']).
ro('s8.v2.pl', [':- dynamic s8/1.', 's8(2).', 's8(5).']).
ro('s9.pl', [':- dynamic s9/1.', 's9(1).', 's9(2).', 's9(3).']).
ro('s9.v2.pl', [':- dynamic s9/1.', 's9(1).', 's9(9).', 's9(3).']).
ro('s10.pl', [':- dynamic s10/1.', 's10(1).', 's10(2).']).
ro('s10.v2.pl', [':- dynamic s10/1.', 's10(3).']).
ro('d.pl', [':- dynamic d/1.', 'd(1).', 'd(1).']).
ro('d.v2.pl', [':- dynamic d/1.', 'd(1).', 'd(2).', 'd(1).', 'd(1).']).
ro('v.pl', [':- dynamic v/2.', 'v(X, Y) :- Y = f(X).', 'v(2, two).']).
ro('v.v2.pl', [':- dynamic v/2.', 'v(A, B) :- B = f(A).', 'v(3, three).']).
ro('st.pl', ['st(1).', 'st(2).']).
ro('st.v2.pl', ['st(2).', 'st(3).']).
ro('sp.pl', [':- dynamic sp/1.', 'sp(1).']).
ro('sp.v2.pl', [':- dynamic sp/1.', 'sp(2).', 'sp(1).']).
ro('sp.v3.pl', [':- dynamic sp/1.', 'sp(2).', 'sp(1).']).
ro('sp.v4.pl', [':- dynamic sp/1.', 'sp(1).', 'sp(2).']).
ro('k.pl', [':- dynamic k/1.', 'k(1).']).
ro('k.v2.pl', [':- dynamic k/1.', 'k(9).']).
ro('m.pl', [':- dynamic m/1.', 'm(1).', 'm(2).']).
ro('m.v2.pl', [':- dynamic m/1.', 'm(3).', ':- findall(X, m(X), L), format("mid: ~q~n", [L]).', 'm(4).']).
ro('e.pl', [':- dynamic e/1.', 'e(1).', 'e(2).']).
ro('e.v2.pl', [':- dynamic e/1.', 'e(1).', 'e(2).', 'e(3).']).
ro('e.v3.pl', [':- dynamic e/1.', 'e(1).', 'e(2).']).
ro('e2.pl', [':- dynamic e2/1.', 'e2(1).', 'e2(2).']).
ro('e2.v2.pl', [':- dynamic e2/1.', 'e2(1).', 'e2(2).', 'e2(3).']).
ro('n.pl', [':- dynamic np/1, nq/1, nr/1.', 'np(1).']).
ro('n.v2.pl', [':- dynamic np/1, nq/1, nr/1.', 'np(1).', 'nq(a).', 'nq(b).', 'nr(1).']).
ro('fresh.pl', [':- dynamic fq/1, fr/1.', 'fq(a).', 'fq(b).', 'fr(1).']).
ro('q.pl', [':- dynamic q/1.', 'q(a).', 'q(1).']).
ro('q.v2.pl', [':- dynamic q/1.', 'q(2).']).
ro('f1.pl', [':- multifile mf/1.', ':- dynamic mf/1.', 'mf(1).']).
ro('f1.v2.pl', [':- multifile mf/1.', ':- dynamic mf/1.', 'mf(3).']).
ro('f1.v3.pl', [':- multifile mf/1.', ':- dynamic mf/1.', 'mf(9).']).
ro('f2.pl', [':- multifile mf/1.', ':- dynamic mf/1.', 'mf(2).']).
ro('of.pl', [':- dynamic of/1.', 'of(1).', 'of(2).']).
ro('of.v2.pl', [':- dynamic of/1.', 'of(0).', 'of(1).', 'of(2).']).
ro('w.pl', [':- dynamic w/1.', 'w(X) :- X = 1.']).
ro('w.v2.pl', [':- dynamic w/1.', 'w(Y) :- Y = 1.', 'w(2).']).
ro('wq.pl', [':- dynamic wq/1.', 'wq(1).']).
ro('wq.v2.pl', [':- dynamic wq/1.', 'wq(''_G7'').']).
ro('wb.pl', [':- dynamic wb/1.', 'wb(1).']).
ro('wb.v2.pl', [':- dynamic wb/1.', 'wb(a_G7).']).
ro('bp.pl', [':- dynamic bp/1.', 'bp(1).']).
ro('bp.v2.pl', [':- dynamic bp/1.', 'bp(1).', 'bp(z).']).
ro('ba.pl', [':- dynamic ba/1.', 'ba(1).']).
ro('ba.v2.pl', [':- dynamic ba/1.', 'ba(x).', 'ba(w).']).
ro('sh.pl', [':- dynamic sh/2.', 'sh(1, 2).']).
ro('sh.v2.pl', [':- dynamic sh/2.', 'sh(_A, _B).']).
ro('g1.pl', [':- multifile mg/1.', ':- dynamic mg/1.', 'mg(1).']).
ro('g1.v2.pl', [':- multifile mg/1.', ':- dynamic mg/1.', 'mg(2).', 'mg(1).']).
ro('g2.pl', [':- multifile mg/1.', ':- dynamic mg/1.', 'mg(2).']).

lrl('lr_a.pl', [':- writeln(read_la).', ':- dynamic la/1.', 'la(1).', 'la(2).']).
lrl('lr_m.pl', [':- module(lr_m, [lm/1]).', ':- writeln(read_lm).', ':- dynamic lm/1.', 'lm(1).', 'lm(2).']).
lrl('sub/lr_s.pl', [':- writeln(read_ls).', ':- dynamic ls/1.', 'ls(1).']).
lrl('lr_p.pl', [':- module(lr_p, [lp/1]).', ':- writeln(read_lp).', ':- dynamic lp/1.', 'lp(1).']).
lrl('lr_g.pl', [':- writeln(read_lg).']).
lrl('lr_x.pl', [':- writeln(read_lx).', 'lx(1).']).
lrl('../lr_w.pl', [':- writeln(read_lw).', ':- consult(library(lr_a)).']).
lrl('lr_u.pl', ['\xFEFF\:- writeln(read_lu).', 'lu(\'é\').']).

%% The vendored SWI libraries a case needs consulted first. SWI finds them on
%% its own library path from the `:- use_module' line in the case; cocolog
%% has no library path, so they are named here and consulted ahead of the
%% case file.
%%
%% THE FILES ARE SWI'S, UNMODIFIED -- see lib/swipl/README.md. Running the
%% very same bytes under both systems is the whole point: if this passes, the
%% copy is faithful AND cocolog runs it faithfully, and if it fails only one
%% of those two can be at fault.
libs(dcg_basics,     [dcg_basics]).
libs(dcg_high_order, [dcg_basics, dcg_high_order]).
libs(pairs,          [pairs]).
libs(assoc,          [assoc]).
libs(ordsets,        [ordsets]).
libs(yall,           [yall]).
libs(aggregate,      [pairs, aggregate]).
libs(ugraphs,        [ordsets, ugraphs]).

libs_for(Root, C, Text) :-
    ( libs(C, Ls) -> true ; Ls = [] ),
    findall(P, ( member(L, Ls), sh_join([Root, '/lib/swipl/', L, '.pl '], P) ), Ps),
    atomic_list_concat(Ps, Text).

%% The checkout, with no slash at its end: working_directory/2 answers one,
%% and a path joined to it with another reads `//', which a load's report
%% names as given where swipl names the file's own path.
checkout(Root) :-
    working_directory(W, W),
    ( atom_concat(Root, '/', W) -> true ; Root = W ).

%% THE ENVIRONMENT A CASE RUNS UNDER, both systems alike (3.77.0): the
%% clock's zone, a POSIX rule the C library reads with no zoneinfo file
%% (CET in winter, CEST in summer), and a locale whose strftime(3) is the
%% C locale's, cocolog's. Every other case runs in the caller's.
case_env(clock, 'TZ=CET-1CEST,M3.5.0,M10.5.0/3 LC_ALL=C.UTF-8 ') :- !.
%% ... and characters past ASCII written as they are
case_env(text_streams, 'LC_ALL=C.UTF-8 ') :- !.
case_env(dict_write, 'LC_ALL=C.UTF-8 ') :- !.
case_env(_, '').

%% One run of one system in a clean sandbox.
run_one(Sandbox, C, Cmd, Text) :-
    shl(['rm -rf ', Sandbox, ' && mkdir -p ', Sandbox]),
    fixtures(C, Sandbox),
    sh_join(['cd ', Sandbox, ' && ', Cmd, ' 2>&1'], InSandbox),
    shell(InSandbox, Text, _).

one_case(Swipl, Sandbox, C) :-
    checkout(Root),
    sh_join([Root, '/test/files/', C, '.pl'], Pl),
    (   exists_file(Pl), unready(C, Why)
    ->  format("     ~w: skipped (~w)~n", [C, Why])
    ;   exists_file(Pl)
    ->  case_env(C, Env),
        sh_join([Env, Swipl, ' -q -g main -t halt ', Pl], SwiCmd),
        run_one(Sandbox, C, SwiCmd, Swi),
        %% `run' takes the LAST argument as the goal when it is given more than
        %% one, so `main' is written out even though it is also the default
        libs_for(Root, C, Libs),
        cocolog(Bin),
        sh_join([Env, Bin, ' --local run ', Libs, Pl, ' main'], CocoCmd),
        run_one(Sandbox, C, CocoCmd, Coco),
        sh_join([C, ': agrees with SWI'], Label),
        (   Swi == Coco
        ->  atom_codes(Swi, Cs), re_lines('.', Cs, Ls), length(Ls, N),
            format("     ~w: ~w line(s)~n", [C, N]),
            check(Label, agrees, agrees)
        ;   atom_concat(Sandbox, '.swi.out', SwiOut), atom_codes(Swi, SwiCs), write_file_from_codes(SwiOut, SwiCs),
            atom_concat(Sandbox, '.coco.out', CocoOut), atom_codes(Coco, CocoCs), write_file_from_codes(CocoOut, CocoCs),
            shl(['diff ', SwiOut, ' ', CocoOut, ' | sed ''s/^/    /'' | head -20 || true']),
            check(Label, differs, agrees)
        )
    ;   sh_join([C, ': no such case'], Label), check(Label, missing, present)
    ).

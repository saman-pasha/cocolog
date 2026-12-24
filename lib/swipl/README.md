# Borrowed from SWI-Prolog

The files in this directory are **not cocolog's**. They are copied unmodified
from SWI-Prolog and carry their own copyright and licence in their headers.
Leave those headers alone: BSD-2-Clause permits the copy on the condition that
the notice, the conditions and the disclaimer travel with it.

| file | upstream path | licence |
|---|---|---|
| `dcg_basics.pl` | `library/dcg/basics.pl` | BSD-2-Clause |
| `dcg_high_order.pl` | `library/dcg/high_order.pl` | BSD-2-Clause |
| `pairs.pl` | `library/pairs.pl` | BSD-2-Clause |
| `assoc.pl` | `library/assoc.pl` | BSD-2-Clause |
| `ordsets.pl` | `library/ordsets.pl` | BSD-2-Clause |
| `yall.pl` | `library/yall.pl` | BSD-2-Clause |
| `aggregate.pl` | `library/aggregate.pl` | BSD-2-Clause |
| `ugraphs.pl` | `library/ugraphs.pl` | BSD-2-Clause |
| `sort.pl` | `library/sort.pl` | BSD-2-Clause |
| `random.pl` | `library/random.pl` | BSD-2-Clause |
| `option.pl` | `library/option.pl` | BSD-2-Clause |
| `dicts.pl` | `library/dicts.pl` | BSD-2-Clause |
| `dif.pl` | `library/dif.pl` | BSD-2-Clause |
| `when.pl` | `library/when.pl` | BSD-2-Clause |
| `clpfd.pl` | `library/clp/clpfd.pl`, by Markus Triska | BSD-2-Clause |

Copyright (c) Jan Wielemaker, University of Amsterdam, VU University Amsterdam,
SWI-Prolog Solutions b.v. All rights reserved. cocolog is BSD-2-Clause too, so
there are no two licences to reconcile — see `../../LICENSE`.

## Which copy

| | |
|---|---|
| version | SWI-Prolog 9.0.4 (`swi-prolog-nox` 9.0.4+dfsg-3.1ubuntu4) |
| taken from | `/usr/lib/swi-prolog/library/dcg/` |
| taken on | 2026-08-22 |
| `dcg_basics.pl` | md5 `0e74fe430f1ef556ab2a1a88e3e21455`, 471 lines |
| `dcg_high_order.pl` | md5 `aca1f300040424e2d6b7fe76a5732761`, 227 lines |
| `pairs.pl` | md5 `62586454a8f61ed0deea4677fcf23f2b`, 187 lines |
| `assoc.pl` | md5 `e519afa46edc8d012064d87090fa7877`, 522 lines |
| `ordsets.pl` | md5 `e39b204972b0f467ccd4587dbe91e805`, 518 lines |
| `yall.pl` | md5 `91983f247a4684d0dc849d4e8409e802`, 574 lines |
| `aggregate.pl` | md5 `a4628e5414a10e58b32d365a9909fa49`, 721 lines |
| `ugraphs.pl` | md5 `d98ed91adeaf7c3426ea4c5b949c8df7`, 627 lines |
| `sort.pl` | md5 `2ee15f29b98c719ec841506d5dfb4fee`, 116 lines (taken on 2026-11-22, for 3.76.0) |
| `random.pl` | md5 `b5d175acd70051d72a140d5d9fffaa66`, 452 lines (for 3.84.0) |
| `option.pl` | md5 `94113c19950230061343da9fdbf9af31`, 380 lines (taken on 2026-12-24, for 4.10.0) |
| `dicts.pl` | md5 `3976e1b5efd8e2695447b806d4586c24`, 319 lines (taken on 2026-12-24, for 5.0.0) |
| `dif.pl` | md5 `991a8ad1273d03262e22ad4dbd2c8659`, 391 lines (taken on 2026-12-24, for 5.2.0) |
| `when.pl` | md5 `9406102fd437ba9c574c42c35a423390`, 263 lines (taken on 2026-12-24, for 5.2.0) |
| `clpfd.pl` | md5 `9a2c00e956a7dd4ec81ed7fca97f335e`, 7903 lines (taken on 2026-12-24, for 5.2.0) |

The checksums are here so a later reader can tell a clean copy from an edited
one, and diff either against a newer upstream without first having to work out
which release it came from.

## Local changes

**None.** The point of a byte-identical copy is that `diff` against upstream is
meaningful. Everything these files needed was built in cocolog instead:

| what they use | where it came from |
|---|---|
| `-->`, `phrase/2,3`, `call_dcg/3` | `../../dcg.cicili` — written, not copied; see the head of that file for why |
| `*->` | the soft cut, `lib/solve.cicili` |
| `code_type/2` | `lib/builtins.cicili` |
| `must_be/2` | `lib/builtins.cicili`, standing in for `library(error)` |
| `'$skip_list'/3`, `'$unbind_template'/1` | `lib/builtins-db.cicili` (3.19.0), swipl's own: ordsets.pl's `ord_intersection/2` and aggregate.pl's `foreach/2` call them. Through 3.18.0 two stand-ins of `ord_intersection/3` and `ord_subtract/3` in `lib/lists.cicili` answered beside ordsets.pl's, each solution more than once |
| `type_error/2`, `domain_error/2`, `compound_name_arity/3` | `lib/builtins.cicili` -- ordsets.pl and assoc.pl call them by name |
| `Head => Body` | swipl's single-sided rule (3.19.0): stored as `Head :- '$ssu', !, Body` by `coco_assert_from` in `lib/kb-consult.cicili`, its head compiled to match without binding the call, and a last clause after the rules that raises `existence_error(matching_rule, Goal)`; see the comment there. Through 3.18.0 it was `Head :- !, Body`, which bound a call's variable where swipl's raises |
| `:- if` / `:- elif` / `:- else` / `:- endif` | conditional reading in `coco_consult`, with conditions decidable below the engine: `true`, `fail`, `\\+`, and `current_predicate(Name/Arity)` against the store -- which answers assoc.pl's probe for SWI's `$btree_find_node` VM intrinsic with the truthful no |
| `div` | the operator in `lib/syntax.cicili`, floored division in `lib/solve-arith.cicili` |
| `copy_term_nat/2`, `instantiation_error/1`, `strip_module/3`, `compound_name_arguments/3`, `cyclic_term/1`, `acyclic_term/1` | `lib/builtins.cicili` -- yall.pl's runtime path. `copy_term_nat` IS `copy_term` here (no attributed variables), and `cyclic_term` answers no, consistently with an engine that assumes acyclic terms throughout |
| `'>>'(?, 0)` after a prefix operator | the reader: a quoted name, or any name with `(` right against it, begins an operand -- `coco_starts_term` in `lib/syntax.cicili` said no to infix-only names and mis-read yall's `meta_predicate` block as `>>`/2 |
| `:- dynamic system:goal_expansion/2` | the qualifier peels off in `coco_dynamic_spec`, the same rule a qualified clause head follows |
| `max(Expr, Witness)`, `min(Expr, Witness)` | added to the NATIVE `aggregate_all/3` in `lib/builtins.cicili`, which shadows the vendored clauses (builtins dispatch ahead of the store) -- the incremental `nb_setarg' paths in aggregate.pl are therefore never reached. The native one answers what swipl's specific clauses answer (count, sum, max, min and the two witness forms) and a bag or a set over a goal that is no `T^G`; anything else -- count(T) and any other template of templates, a bag or a set over `T^G` -- it declines to the vendored general clause (3.75.0) |
| `error:has_type(assoc, _)` (a module-qualified clause head) | the qualifier is stripped on assert -- one namespace |
| `collation_key/2`, and `'$skip_list'/3`, `plus/3`, `must_be/2` | sort.pl's: `collation_key/2` in `lib/builtins-db.cicili` (3.76.0), the text itself as a string, which is swipl's key under LC_COLLATE C and C.UTF-8 -- cocolog has no locales (COMPAT.md); the other three were here already. sort.pl's own `must_be(L, list)`, its arguments the other way round, answers a list that is no proper list with swipl's existence_error(type, L) |
| `:- module`, `:- use_module`, `:- autoload`, `:- meta_predicate`, `:- multifile` | accepted and ignored by `coco_directive` in `lib/kb-pred.cicili` |
| `:- set_prolog_flag(generate_debug_info, false)` | accepted and ignored: cocolog never generates what it asks to switch off |

**sort.pl, random.pl and option.pl are not read at start-up** (3.76.0, 3.84.0,
4.10.0), where the eight others are. sort.pl, as the other two, is
read when a program asks, by a `use_module(library(sort))`, which finds it on
the library path (`<exedir>/lib/swipl` is its last entry), or by a first
call of `predsort/3` or `locale_sort/2`, which lib/autoload.cicili rows
beside cocolog's own modules' names (tools/autoload/tables.pl reads the
file's module/2), as swipl's autoloader brings it. So no start pays for it.
A first call made while another thread runs an engine is the unknown
procedure it was (COMPAT.md, the autoload's row).

**Known divergences, recorded rather than papered over -- and the ones
closed.** `aggregate_all(count(Expr), Goal, R)` is SWI 9.0.4's since
3.75.0: the native builtin declines it to the vendored general clause,
which reads the compound template through its nested-template rules --
an unbound Expr is `sum(_)`, the answer `count(Sum)` -- where through
3.74.0 it counted the solutions, as SWI's own documentation says count/1
does; so is a bag or a set over a goal `T^G`, whose `^` the general
clause takes off (through 3.74.0 the goal ran as it stood, an unknown
procedure (^)/2). test/files/aggregate.pl holds both to swipl.
`foreach/2` (exported by aggregate.pl) runs since 3.19.0, over the
`'$unbind_template'/1` built for it (test/files/vendored.pl); through
3.18.0 it raised existence_error.

**`:- module/2`'s export list is ignored**, because cocolog has one namespace.
Every predicate in these files is callable, including the ones upstream keeps
private. That is a real difference in behaviour and not a shim.

## What is NOT copied

`boot/dcg.pl` — SWI's own translator. About half of it is source-position terms
and `q(M,C,Pos)` module qualification, machinery for a module system and an
error reporter cocolog does not have. What survives removing both is short
enough to write, and writing it keeps the core free of third-party code.

## Consulting them

They are ordinary Prolog files, not modules in cocolog's sense — nothing
registers them and no C is attached:

```sh
cocolog --local run lib/swipl/dcg_basics.pl my_program.pl main
```

With more than one argument `run` takes the LAST as the goal, so `main` has to
be written out once a library is listed alongside the program.

`test/files.pl` consults them the same way for the conformance cases -- the
programs under `test/files/` are run by BOTH `swipl` and cocolog and their
output compared line for line, which is what proves the copy runs here as it
does there.

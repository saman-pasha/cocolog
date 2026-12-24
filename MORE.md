# cocolog

![cocolog, the bridge between the three](art/banner.svg)
**Computation become durable knowledge.**

A Prolog interpreter whose running state is data, so it can be suspended into
a database and finished by a different process.

cocolog is written in [Cicili](https://github.com/saman-pasha/cicili) and keeps
its knowledge base in [ZiguratIP](https://github.com/saman-pasha/ziguratip).
It uses both and modifies neither.

**And its flow libraries are among the most powerful debugging tools a Prolog
has: a program charted without running it, and a run explained at no cost to
it -- [below](#the-flow-libraries-debugging-a-prolog-program-by-reading-it-not-stepping-it).**

```console
$ cocolog --kb demo forget                       # start from an empty knowledge base
forgot 0 clause(s) in 'demo'

$ cocolog --kb demo consult demo/family.pl
consulted 12 clause(s) into 'demo'

$ cocolog --kb demo start job "ancestor(tom,X)"
started 'job'

$ cocolog --kb demo --steps 12 step job          # one process
  1. ancestor(tom,bob)
  2. ancestor(tom,liz)
  3. ancestor(tom,ann)
  4. ancestor(tom,pat)
job: suspended at 12 inference(s), 4 answer(s) this turn

$ cocolog --kb demo --steps 12 step job          # a different process
  1. ancestor(tom,jim)
  2. ancestor(tom,zoe)
job: suspended at 24 inference(s), 2 answer(s) this turn
```

Between those two commands the machine was not in memory anywhere. It was
fifteen kilobytes of ASCII in a table, in four chunks: about a hundred bytes
of proof, and the names of every atom and functor it might meet -- some five
hundred atoms, most of them interned by the libraries read at start-up.

## The flow libraries: debugging a Prolog program by reading it, not stepping it

**`library(flow/chart)` and `library(flow/debug)` are among the most powerful
debugging tools a Prolog has, and the most precious thing in this repository
for anyone who writes Prolog.** A tracer shows one port at a time and leaves
the reader to rebuild the picture from them; these build the picture -- for a
person as an SVG, for an agent as XML and as text, every place named by its
FILE:LINE:COL.

* **What a program CAN do, without running it** (`library(flow/chart)`):
  each predicate drawn from the query down to the C it reaches -- the mode of
  every argument, how each predicate can end (det, semidet, nondet), where
  every failure goes, the threads, channels and processes it starts -- and
  what is wrong, printed as a compiler prints it: a call nothing answers
  (with the name it was probably meant to be), an argument free where the
  engine refuses one, left recursion, a clause never tried, a determinism
  promise not kept, a thread never joined, a lock kept on a way out, a
  predicate whose clauses are not together. The tables a program declares
  as it runs and the C predicates of its own modules (`modules(Files)`,
  read from their Cicili sources) count as defined.
* **What a query DID, at no cost to the run** (`library(flow/debug)`): the
  program runs untraced, at full speed, in a child process, to the window of
  inferences asked for -- the same numbers in every run -- and only that
  window is recorded and drawn over the chart: the path heavy, failures red,
  an exception purple, every value that crossed into a variable the source
  names. A JOURNAL answers every call that reaches the world (the clock, a
  file, a stream, a thread, the knowledge base), so the replay is the run it
  explains and does nothing twice.
* **Questions, where a debugger would have you step**: WHY a run failed --
  every clause tried and the call each failed at, and where a failed search
  got FURTHEST (`flow_why/2`, `flow_why_furthest/2`) -- or RAISED: the calls
  the exception ended, the branch a choice took to raise it and every
  condition it ran, the failure the raise answered, and, when a catch's
  recovery raised it, the exception that catch took
  (`flow_why_raised/2,3`); WHEN something first
  held -- its inference, found by bisecting over fast runs (`flow_when/4`);
  what CHANGED between two runs -- before and after an edit, or two goals
  that should behave alike: the inputs answered differently, deepest first,
  which is where a regression began (`flow_diff/3`); where the
  steps WENT (`profile(P)`, which also says how many of them were
  inferences: a `true` or a `=/2` is a step and no inference); and where
  the TIME went (`time(T)`), the run untraced under a clock read at every
  step, so the one step that costs a thousand -- a sort, a findall/3's copying, a store's lookup
  -- is found among the cheap ones a count weighs alike. Each predicate's
  row says where its largest call was made, by window and step, so a
  small window recorded around that step reads the call with its
  arguments. For the WHOLE run's own time, predicate by predicate,
  however long the run, there is `flow_run_time/3` (`profile=run`).
* **Built for a program the size of a real one**: a library program of
  20 899 lines (2 755 panels) is charted once and the chart kept, so a debug
  run of it takes 4 seconds where it took 57, and the
  39 of its predicates whose clauses stand apart are named by the chart.

```console
$ cocolog -s tools/flow/debug.pl -- 'find(z, V)' test/flowdebug/run.pl /tmp/find txt=true
/tmp/find.svg
/tmp/find.xml
/tmp/find.txt
find(z, V): false at inference 7; recorded 1 to 7; diverged no
$ cat /tmp/find.txt
% find(z, V): false at inference 7; recorded 1 to 7; diverged no; 7 calls
% file: test/flowdebug/run.pl
1 find(z,_G6) fail [c1] query.g1
2   lookup(z,_G6) fail [c1] p1.c1.g1 :35:15
3     pairs(_G159) exit pairs([a-1,b-2,c-3]) [c1] p2.c1.g1 :37:17
4     member(z-_G6,[a-1,b-2,c-3]) fail [h1 c2] p2.c1.g2 :37:28
5       member(z-_G6,[b-2,c-3]) fail [h1 c2] -
6         member(z-_G6,[c-3]) fail [h1 c2] -
7           member(z-_G6,[]) fail [h1 h2] -
% where it got furthest:
%  find(z,_G6): clause 1, the furthest of 1 tried: 0 of its calls exited (call 1)
%    lookup(z,_G6): clause 1, the furthest of 1 tried: 1 of its calls exited (call 2)
%      member(z-_G6,[a-1,b-2,c-3]): failed, nothing of the program's to say why (call 4)
```

Lessons [50](tutorials/library/50-flowchart.pl) and
[51](tutorials/library/51-flowdebug.pl) walk through both,
[DESIGN-flow.md](DESIGN-flow.md) is the design, and [TRACING.md](TRACING.md)
the tracer underneath.

## The one decision everything follows from

A term is an **index into a flat array of 64-bit cells**, not a pointer into a
graph, and the resolution engine **never recurses in C**: the continuation is a
term on the heap and the choice points are an array of integers.

Written the natural way — malloc'd term nodes, a recursive `solve()` that uses
the C stack as its continuation — an interpreter is half the length. But its
state is then pointers and stack frames, and neither is data. cocolog exists to
stop mid-proof and go into a database, so:

| | |
|---|---|
| terms are indices | an array of indices is position independent: write it out, read it back at a different address, and every reference still means what it meant |
| the continuation is a term | `'$k'(Goal, Barrier, Rest)` on the heap, so a pending goal is a cell like any other |
| a cut barrier travels per goal | a suspended machine has to remember the barrier of *every* pending goal, not just the current one |
| choice points are integer frames | `{kind, goals, trail_mark, heap_mark, call, pred, clause_ix, barrier}` and nothing else |

`lib/state.cicili` is what that buys: freezing a machine is printing six arrays
and thawing one is reading them back. There is no graph walker, no pointer
fixup and no stack to reconstruct — and there could not be one, because a C
stack is not something you can write to a table.

## Layout

```
lib/term.cicili        cells, the machine, interning, unification with a
                       trail, copying, and a compile-time term DSL
lib/syntax.cicili      the operator table, the reader and the writer
lib/kb.cicili          the clause store, and the hook a backend fills in
lib/solve.cicili       the engine: continuation, choice stack, cut, negation,
                       if-then-else, and the builtins
lib/module.cicili      the module seam: a bridge between C and Coco
lib/files.cicili       SWI's Files library, as a module
lib/lists.cicili       SWI's Lists library, as a module
lib/apply.cicili       SWI's Apply library -- clauses only, no C at all
lib/builtins.cicili    the ISO core builtins cocolog was missing, plus
                       format/1,2,3, code_type/2 and must_be/2
lib/dcg.cicili         definite clause grammars: the --> translation, and
                       phrase/2,3
lib/swipl/             EIGHT of SWI's own libraries -- assoc, pairs,
                       ordsets, yall, aggregate, ugraphs, dcg/basics and
                       dcg/high_order -- copied unmodified under their own
                       BSD-2 headers and read at start-up, so they are
                       there with no import
lib/library.cicili     use_module, like SWI's: libraries load at run time --
                       registered modules, Name.so (dlopen'd Cicili modules)
                       and Name.pl on $COCOLOG_LIBRARY
lib/sdk.cicili         what a LOADABLE module is written against: the module
                       API over opaque engine types, for Cicili modules
                       compiled outside this build
lib/state.cicili       freeze and thaw
lib/zigurat-kb.cicili  the knowledge base over Zigurat's binary protocol
lib/zeytun-kb.cicili   the same, over Zeytun's HTTP pages (read only)
lib/zigurat.cicili     Cicili declarations for the C client, and a front end
lib/zeytun.cicili      the same for the page client

library/               THE LIBRARY PATH, and what ships on it: http.pl
                       (HTTP/1.1 as a grammar), httpd.pl (a server whose
                       pages are clauses), websocket.pl (RFC 6455: a
                       client, and a page that answers websocket(Goal)),
                       json.pl, xml.pl and html.pl (a
                       term as a document, and back), ca.pl (a certificate
                       authority as rules), tensor_expr.pl (tensor
                       expressions over the torch module: a DCG from an
                       expression to the goals it stands for),
                       flow/chart.pl and its parts in flow/ (a predicate
                       drawn from the query to C, and the threads it
                       starts, as an SVG and an XML), flow/debug.pl and
                       its parts in flow/dbg*.pl (what a query did, drawn
                       over its chart: the path, the failures, the values
                       that crossed), kbs.pl, cowork.pl, distribute.pl,
                       replicate.pl, outbox.pl, main.pl, astar.pl, hex.pl,
                       template.pl (text with holes: values, conditions,
                       loops, ranges and queries, escaped for text,
                       HTML, XML or JSON),
                       async.pl (Go's go, yield, await and channels as
                       green threads on eight workers over one shared
                       store -- tier 1 since 2.8.0, preloaded),
                       clay_ray.pl and llm.pl, and the .so's and
                       flow/tables.pl that `make modules' builds
modules/               the LOADABLE modules, twenty, one directory each --
                       tcp, thread, process, text, os, signal (POSIX
                       signals as catchable errors at the next step),
                       curl, bigint, torch, tensorflow, numpy, opencv,
                       ray, clay (a user interface as a term, laid out by
                       Clay), stream (files as streams: bytes, text,
                       terms, formatted) and ZiguratIP's cryptography:
                       sha, aes, der, x509, tls.
                       None is part of
                       `make': a cocolog with no libtorch, no libcurl and no
                       OpenCV still builds and still runs. `make' DOES need a
                       built ZiguratIP, because the embedded store is part of
                       the binary -- `make EMBED=0' is the build that does not
tools/cc/              the toolchain, and it is clang: cc and cxx (clang++,
                       with the one flag Ubuntu makes necessary), which on
                       x86-64 both pad every jump off a 32-byte boundary;
                       compiler.sh, which says WHICH clang; env.sh, which
                       puts the directory first on PATH; and gcc, g++,
                       clang and clang++, shims for the one build step that
                       names a compiler outright
tools/cocolint/        THE DIALECT LINTER, and the deterministic half of the
                       NL-to-cocolog agent around it -- the clause reader as
                       one grammar, the rules as clauses, the dialect card
                       whose citations are checked rather than trusted, the
                       retrieval index, the collision oracle and the gates.
                       Every line of it is cocolog: `sh tools/cocolint/lint.sh
                       FILE.pl', `sh tools/cocolint/lint.sh --auto' for what
                       changed, or `make lint FILES=FILE.pl'. Named for the
                       part a person runs by hand

client/                the two protocols, in C. No C++, no ZiguratIP headers:
                       libc and the sockets API and nothing else -- except
                       tls.c, the ONE unit that knows OpenSSL exists, which
                       both reach through six functions behind an opaque
                       pointer, weakly, so a build without OpenSSL still
                       links and says so by name
parsi/                 the schema and the pages, compiled into a ZiguratIP
                       home by ZiguratIP's own parsi compiler
cocolog.cicili         the program
test/                  the suite, test/run.pl the runner: seven .cicili
                       programs for the engine's foundations, and every
                       other case a cocolog script on test/prelude.pl;
                       groups.pl and ruler.pl are the concurrent ones, crowds of
                       processes rather than .cicili; tls.pl, httpd-tls.pl and
                       zigurat-tls.pl are the three that raise real handshakes
                       between real processes
test/files/            Prolog programs run by BOTH swipl and cocolog, with
                       their output compared line for line
tutorials/             DOCUMENTATION THAT RUNS -- four categories, and
                       every claim outside tensor/ is a `must/3' that
                       fails the file when it stops being true:
                       basics/ (thirteen lessons, the language itself),
                       library/ (fifty-three: the library path, ONE PER
                       LIBRARY that ships, and the linter), tensor/
                       (forty-two networks, three processes each),
                       opencv/ (twenty-three lessons of image
                       processing). `cocolog -s test/tutorials.pl'
demo/family.pl         something to run it on
demo/clay-widgets.pl   a window of every shape library(clay) lays out --
                       menu, cards with tooltips, progress bars, a counter
                       and a switch, a table in a scroll container, an
                       image, a custom element -- the world as clauses
emacs/                 cocolog-mode: a Prolog major mode with colours for
                       variables and execution graphs drawn under the rules,
                       its engine held to this interpreter
colab/                 train on a Colab GPU, query from anywhere: the
                       notebook, and COLAB.md for the arrangement it runs
coworker/              coworking: cocolog instances working one problem
                       together through knowledge bases -- the accumulator
                       (fan-in) and the balancer (all-gather)
art/                   the banners, hand-drawn SVG with PNG renders: the
                       README strip and the 1280x640 social preview
```

## Installing

`sh install/install-linux.sh` (Debian, Ubuntu, Fedora) or `sh install/install-macos.sh`
does everything below on one machine — packages, the two sibling checkouts,
ZiguratIP, cocolog, its schema and modules — and ends by printing the exports;
[install/README.md](install/README.md) has the knobs.

### Or in Docker

It works on any machine that runs Docker — a Mac included, where the image
runs in Docker's Linux VM. The [Dockerfile](Dockerfile) runs that same
`install/install-linux.sh` on Ubuntu 24.04, and says what it adds to the
script, what it checks, and what its builds measured. **A Docker build is
two images, built together by `make docker`:**

| image | what is in it |
|---|---|
| `cocolog` (tags `VERSION`, `latest`) | cocolog, its fifteen loadable modules, ZiguratIP — and no Python |
| `cocolog:ray-torch-numpy` (tags `VERSION-ray-torch-numpy`, `ray-torch-numpy`) | the same, and `library(ray)` with `library(clay_ray)` (raylib 6.0, drawing on Xvfb's screen when there is no other), `library(torch)` (PyTorch's CPU libraries) and `library(numpy)` — torch's pip brings Python into this one anyway, and numpy embeds it |

Any other mix is a build argument away — `WITH_NUMPY`, `WITH_OPENCV`,
`WITH_RAY`, `WITH_TORCH`, each `0` unless given:

```sh
docker build --build-arg WITH_OPENCV=1 -t cocolog:opencv .
```

Then:

```sh
docker run --rm cocolog --version
docker run --rm cocolog query 'X is 6*7, write(X), nl'
docker run --rm -it cocolog                                  # the REPL
docker run --rm -v "$PWD":/work cocolog --embed KB -s program.pl
```

The last runs `program.pl` from the current directory with its knowledge
base in `./KB` beside it, no server needed; a second run finds what the
first left there. A program that opens a window runs in the
ray-torch-numpy image on a virtual screen:

```sh
docker run --rm --init -e LP_NUM_THREADS=2 -v "$PWD":/work --entrypoint xvfb-run cocolog:ray-torch-numpy -a cocolog -s game.pl
```

`--init` is not optional there: without it `xvfb-run` is the container's
first process, waits for a signal that process never receives, and hangs.
`LP_NUM_THREADS=2` is a saving, not a requirement: with no GPU the window
is drawn by Mesa's software renderer, which starts a thread for every CPU
the container sees. A 1440×860 scene of 234 hexagons at 30 frames a second
used 1.25 cores with sixteen threads and 0.75 with two, at the same frame
rate.

**An image moves to another machine as a file**, so it is built once and
used anywhere Docker runs Linux x86-64 images — a Windows PC included.
`make docker-save` writes both images into `dist/` with their checksums in
`dist/SHA256SUMS`; by hand it is

```sh
docker save cocolog | gzip > cocolog.tar.gz     # where it was built
docker load -i cocolog.tar.gz                   # on the other machine, once
```

On Windows, in PowerShell, the commands above are the same but for the
mount, which names the current folder as `${PWD}`:

```powershell
docker run --rm cocolog query 'X is 6*7, write(X), nl'
docker run --rm -v "${PWD}:/work" cocolog --embed KB -s program.pl
```

and in `cmd.exe` the mount is `-v "%cd%:/work"` and a query takes double
quotes. A program saved with Windows line endings reads as it would on
Linux. **The image has been run on macOS only.** The embedded store maps its
files into memory, which on a mounted Windows folder goes through Docker
Desktop's file sharing; if a store there misbehaves, keep it in a Docker
volume instead and only the program in the folder:

```powershell
docker run --rm -v "${PWD}:/work" -v cocolog-kb:/kb cocolog --embed /kb -s program.pl
```

An ARM machine — a Windows laptop on Snapdragon, a Mac on Apple silicon —
should build its own image from the Dockerfile rather than load an x86-64
one. And a checkout made on Windows must keep Unix line endings in its
shell scripts for `docker build` to work there: clone it with `git clone -c
core.autocrlf=false`.

### By hand

What the build needs on the machine:

* **SBCL** — Cicili is Lisp that emits C, and `sbcl` runs it. Needed only to
  build. Debian's and Ubuntu's 2.2.9 starts with a 1 GB heap, which a build
  of cocolog exhausts midway; every build step here runs `sbcl` through
  `tools/cc/sbcl`, which gives it 8192 MB when its own default is smaller
  (`COCO_SBCL_HEAP=N` for another size; a `--dynamic-space-size` you pass,
  as in `make SBCL="sbcl --dynamic-space-size 12288"`, is obeyed as
  written). The size is reserved, not taken: the transpile of
  cocolog.cicili holds about 2.4 GB at its peak and its process's resident
  peak is about 3.2 GB, the C compiler's beside it at the end; 4096 MB, the
  size through 3.78.22's first commit, no longer has room for its
  collections.
* **Cicili 2.0.0 or later** — since 1.10.7 cocolog's reader asks Cicili's
  `(inline)` to inline a static function. Through 1.0.1 `(inline)` emitted a
  weak symbol, which clang refuses on a static function (`weak declaration
  cannot have internal linkage`), so an older checkout stops the build
  there: pull it.
* **clang, clang++ and GNU make** — every build here is clang and never gcc:
  the interpreter, the embedded store, every module, and ZiguratIP and the
  Parsi objects its server loads, because they all end up in one address
  space. `tools/cc` sees to it even where Cicili names `gcc` outright;
  `CICILI_CC` and `CICILI_CXX` choose a particular clang, and the install
  scripts refuse anything that is not one (16 or later on Linux). The
  interpreter is C; the embedded engine and the torch module are C++.
* **libtorch** — optional, and only `make modules` wants it: it builds
  `library/torch.so`, and the cocolog binary links no libtorch at all.
  `$LIBTORCH` names the directory that HOLDS `include/` and `lib/` (for
  headers under `/usr/local/include/torch/...` and dylibs under
  `/usr/local/lib`, that is `LIBTORCH=/usr/local` — not `/usr/local/lib`);
  `$TORCH_INCLUDE` and `$TORCH_LIB` name the two halves outright and win
  over it, which is what a machine that splits them needs (a Debian
  `libtorch-dev`: headers in `/usr/include`, objects in
  `/usr/lib/<triple>`). With none of the three set the pip `torch` package
  (`pip install torch`) is asked. `sh modules/torch/build.sh` names the
  half it could not find.
* **SWI-Prolog** — optional; only the `files` test case compares against it,
  and it SKIPs when `swipl` is absent.
* **Versions.** `library(torch)` is built and gated against libtorch
  **2.13.0** (Homebrew `pytorch`, macOS) and torch **2.11.0+cu128** (pip,
  Ubuntu 22.04, the Colab VM); `library(tensorflow)` against TensorFlow
  **2.20.0** (pip, the same VM) and libtensorflow **2.21.0** (Homebrew,
  macOS). Earlier 2.x releases of
  either should build — the module code uses nothing newer than the C++
  API libtorch has carried since 1.x and TensorFlow's C API, stable across
  2.x — but those are the ones that have been run.

Three checkouts, side by side:

```sh
git clone https://github.com/saman-pasha/cicili
git clone https://github.com/saman-pasha/ziguratip ZiguratIP
git clone https://github.com/saman-pasha/cocolog
```

**Set these three, and put them in your shell profile** (`~/.zshrc` or
`~/.bashrc`) — every build and every test shell needs all of them, and a
shell without them fails with `set CICILI to a Cicili checkout` or, worse,
builds against the wrong tree:

```sh
# Coco requisites
export CICILI="$HOME/Projects/GitHub/cicili"        # the Cicili checkout, for sbcl
export ZIGURATIP="$HOME/Projects/GitHub/ZiguratIP"  # the BUILT ZiguratIP checkout
export ZIGURATIP_HOME="$ZIGURATIP/home"             # and its home (make takes this one
                                                    # when it is not set)

# macOS, libtorch via Homebrew: headers land in /usr/local/include and
# dylibs in /usr/local/lib, so the root that holds both is /usr/local.
# Naming the two halves as well is never wrong, and is the only way to
# say it on a machine that keeps them apart.
export LIBTORCH="/usr/local"
export TORCH_INCLUDE="/usr/local/include"
export TORCH_LIB="/usr/local/lib"
```

(On Linux with the pip `torch` package, the last three are not needed —
everything asks Python where the package lives.)

Build ZiguratIP first — `make` in its checkout, with the same clang and the
same `CICILI`, since its storage engine (`MVCCS-cicili/`) is Cicili too —
which fills `ZiguratIP/home` with its libraries, its `parsi` compiler and
the server binary. Then:

```sh
cd cocolog
make            # the C client and the ONE cocolog binary
make schema     # compile the Parsi objects into $ZIGURATIP_HOME ($ZIGURATIP/home
                # when ZIGURATIP_HOME is not set)
make modules    # every loadable module this machine can build; the rest
                # are SKIPPED, each by name
make test       # the suite; the database tests skip without a server
```

**`make` NEEDS A BUILT ZiguratIP and `make EMBED=0` DOES NOT.** The embedded
store is genuinely part of the binary -- it is transpiled from ZiguratIP's
own engine source and links its `libCore` and `libStreamIO` -- so a plain
`make` on a machine where ZiguratIP will not build produces nothing at all.
`make EMBED=0` leaves the store out and gives up `--embed` and nothing else:
`--local`, the server over `--kb`/`--tcp`/`--tls`, `--http`/`--https`, every
tier-1 and tier-2 library and every loadable module all work, and `--embed`
refuses by name rather than failing strangely. Measured on this Mac: 381 KB
against 632 KB. It is the build for a machine that only ever proves goals
locally or against a server somebody else runs -- reported by cicili-lang,
whose C++ gates use no store at all and which could not get a binary from a
fresh Ubuntu clone because ZiguratIP's MVCCS would not compile.

And it runs — the first three need nothing else on the machine at all:

```sh
./cocolog --version                           # `cocolog X.Y.Z', on stdout
./cocolog                                     # the toplevel: ?- awaits
./cocolog query "X is 2 + 2"                  # local: memory, the default
./cocolog -s myscript.pl                      # load it, prove main; the
                                              # EXIT CODE says whether it
                                              # proved -- a script's verdict
./cocolog --embed run tutorials/tensor/07-xor.pl train   # the store at ./KB
ZIGURATIP_HOME=$ZIGURATIP/home LD_LIBRARY_PATH=$ZIGURATIP/home/lib \
  $ZIGURATIP/home/bin/ziguratip &             # the server
./cocolog --kb demo consult demo/family.pl    # naming a kb chooses it
```

Bare `cocolog` is what bare `swipl` is — a toplevel. Line editing is built
in — the emacs keys, the arrows, and a history walked with `C-p` that
survives in `~/.cocolog_history` — written into the binary rather than
linked, GNU readline's license not being this project's. `?- ` reads a goal to
its full stop, over as many lines as it takes; answers come back under the
query's own variable names, in SWI's shapes down to the aliases (`X = f(Z),
Y = Z.` answers `X = f(Y), Z = Y.`, held to a live SWI); `;` asks for
another solution, and the punctuation is honest — an answer that left no
choice point ends `.` with nobody asked. `[family].` consults `family.pl`,
what one goal asserts the next goal sees, `halt.` leaves. It runs in any of
the four arrangements: against a store or the server, every finished goal is
one committed transaction, so a toplevel session is also the quickest way to
poke at a knowledge base other processes are working.

`--version` answers on **stdout** and nothing else is on the line, so
`V=$(cocolog --version)` is the whole of asking; `--help` explains, and goes
to stderr the way a usage message should. The number goes up with every
change that produces a new binary — the patch by default, the minor when
something new is reachable from a program, the major when a program that
worked stops working. A documentation-only commit does not bump it: there is
no new binary for the number to describe.

There is one `cocolog` binary and it is the full one: the interpreter and the
embedded MVCCS engine, both in it, and every module beside it in `library/`,
loaded when a program asks. Which knowledge base a
run uses is a runtime choice among four arrangements — `--local` (memory,
the default when no other arrangement is named),
the server (`--tcp`/`--tls`, or `--kb`/`--host`),
`--http`/`--https` (Zeytun, read only), and
`--embed [DIR]` (the store inside the process; a bare
`--embed` opens `./KB`) — never a build. Cicili is needed only to build:
`sbcl` runs `cicili.lisp` over the `.cicili` files and out comes C. The
embedded engine links against the built ZiguratIP's `Core` and `StreamIO`,
`library/torch.so` against libtorch, and a server is needed only when a run
chooses the server arrangement.

## Learning it: `tutorials/`, in four categories

Documentation that RUNS. **131 files**, and `cocolog -s test/tutorials.pl`
runs every one of them as a case of the suite.

```sh
./cocolog run tutorials/basics/01-facts-and-rules.pl main
COCOLOG_LIBRARY=$PWD/library ./cocolog run tutorials/library/12-json.pl main
./cocolog --embed /tmp/t run tutorials/tensor/07-xor.pl train
```

### `basics/` — thirteen lessons, the language itself

Nothing but the binary: no library path, no database, no build flag.
Read them in order — each leans on the one before.

| | teaches |
|---|---|
| [01-facts-and-rules](tutorials/basics/01-facts-and-rules.pl) | a fact, a rule, a query, and what a variable is |
| [02-unification](tutorials/basics/02-unification.pl) | the one operation underneath everything; `=`, `\=`, `==`, the occurs check |
| [03-lists](tutorials/basics/03-lists.pl) | `[H\|T]`, and why `append/3` runs backwards |
| [04-arithmetic](tutorials/basics/04-arithmetic.pl) | `is` vs `=`, and the evaluable functors |
| [05-backtracking-and-cut](tutorials/basics/05-backtracking-and-cut.pl) | choice points, `!`, and the four shapes it appears in |
| [06-findall-and-friends](tutorials/basics/06-findall-and-friends.pl) | `findall`, `bagof`, `setof`, `aggregate_all`, and the free-variable rule |
| [07-assert-and-retract](tutorials/basics/07-assert-and-retract.pl) | a program that edits itself, and a call -- `retract/1`'s too -- seeing the clauses that stood when it began |
| [08-atoms-text-and-codes](tutorials/basics/08-atoms-text-and-codes.pl) | atoms, codes, and the string you have to ask for |
| [09-exceptions](tutorials/basics/09-exceptions.pl) | failure is not an error; `catch/3`, `throw/1`, ISO error terms |
| [10-grammars](tutorials/basics/10-grammars.pl) | `-->`, `phrase/2,3`, and a parser that also generates |
| [11-the-knowledge-base](tutorials/basics/11-the-knowledge-base.pl) | **the one that is not in any other Prolog book**: the store outlives the process |
| [12-globals-and-mutable-terms](tutorials/basics/12-globals-and-mutable-terms.pl) | state by name and terms written in place: `nb_setval/2`, `nb_current/2`, `setarg/3` and `nb_setarg/3` |
| [13-characters](tutorials/basics/13-characters.pl) | text counted in characters, SWI's way and the default since 2.0.0, and in bytes on request: `:- set_prolog_flag(text_units, bytes).` |

Five of them exist because cocolog differs, and each difference is
checked by a `must/3` in the file that teaches it: `double_quotes`
DEFAULTS to `codes`, so `"hi"` IS `[104,105]` in a file that does not set
the flag (08); **every builtin is
deterministic**, and the predicates that enumerate -- `between/3`,
`atom_concat/3`'s (-,-,+) -- are clauses rather than builtins, because a
choice point needs the engine's own stack (08; `retract/1` and `clause/2`
are constructs that keep a frame of their own, since 3.28.0, 07); an integer stops at 64 bits,
`int_overflow` past them where SWI goes on in a bignum (04), and a rational
-- exact, `1r2`, since 2.5.0 -- stops where its numerator or denominator
does, with SWI's whole arithmetic beside it (04); text is counted in characters as SWI counts it, and in bytes
where a program asks, which SWI has no flag for (08, 13); and 11 is the
claim the whole project exists to make, in four lines of Prolog.

### `library/` — fifty-three lessons: the path, then one per library that ships

Tier 1 first — the twelve that answer with no import at all — then the
thirty-nine on the library path, cocolint's lesson among them though it is
a tool rather than a library.

| | | |
|---|---|---|
| [00-the-library-path](tutorials/library/00-the-library-path.pl) | — | the two tiers, the four search directories, and how to check which tier something is in |
| [01-lists](tutorials/library/01-lists.pl) … [11-ugraphs](tutorials/library/11-ugraphs.pl) | tier 1 | `lists`, `apply`, `files`, `builtins`, `dcg`, `assoc`, `pairs`, `ordsets`, `yall`, `aggregate`, `ugraphs` |
| [12-json](tutorials/library/12-json.pl) [13-xml](tutorials/library/13-xml.pl) [14-html](tutorials/library/14-html.pl) | tier 2 | a term as a document, and back |
| [15-http](tutorials/library/15-http.pl) [16-httpd](tutorials/library/16-httpd.pl) [17-tcp](tutorials/library/17-tcp.pl) [18-thread](tutorials/library/18-thread.pl) | tier 2 | the grammar, the server, the socket seam, the threads |
| [19-zigurat](tutorials/library/19-zigurat.pl) | tier 1 | the connection to a server, compiled in |
| [20-curl](tutorials/library/20-curl.pl) [21-bigint](tutorials/library/21-bigint.pl) [22-torch](tutorials/library/22-torch.pl) | tier 2 | an HTTP client, integers past 64 bits, and Prolog that trains |
| [23-sha](tutorials/library/23-sha.pl) [24-aes](tutorials/library/24-aes.pl) [25-der](tutorials/library/25-der.pl) [26-x509](tutorials/library/26-x509.pl) [27-ca](tutorials/library/27-ca.pl) [28-tls](tutorials/library/28-tls.pl) | tier 2 | ZiguratIP's cryptography: digests, a cipher, the encoding X.509 is made of, certificates, a certificate authority as rules, and a connection that knows who is on it |
| [29-ray](tutorials/library/29-ray.pl) | tier 2 | a game window, 2D, 3D and textures, from clauses |
| [30-hex](tutorials/library/30-hex.pl) [31-astar](tutorials/library/31-astar.pl) | tier 2 | hexagonal-grid arithmetic, and shortest paths over a graph of goals |
| [32-process](tutorials/library/32-process.pl) [33-text](tutorials/library/33-text.pl) [34-kbs](tutorials/library/34-kbs.pl) [35-os](tutorials/library/35-os.pl) | tier 2 | what a suite is written with: processes, grep and sed as clauses, many knowledge bases from one script, and the system asked rather than a shell |
| [36-llm](tutorials/library/36-llm.pl) | tier 2 | a language model as a goal |
| [37-lint](tutorials/library/37-lint.pl) | a tool | cocolint, the dialect linter, and why it is clauses |
| [38-main](tutorials/library/38-main.pl) | tier 2 | a command line as terms: `main/0`, `argv_options/3`, and the `--` before a program's own arguments |
| [39-tensor-expr](tutorials/library/39-tensor-expr.pl) | tier 2 | `tensor_expr`: an expression is a list of tensor goals, `:=` runs it, and the list is the same program under both execution paths |
| [40-numpy](tutorials/library/40-numpy.pl) [41-opencv](tutorials/library/41-opencv.pl) | tier 2 | numpy arrays as clauses, and OpenCV's images as handles -- the doorway to `opencv/` |
| [42-cowork](tutorials/library/42-cowork.pl) | tier 2 | a crew of workers that outlives the turn |
| [47-clay](tutorials/library/47-clay.pl) | tier 2 | `clay`: a user interface as a TERM — a tree of boxes laid out by Clay into render commands, held to the coordinate with no window; `library(clay_ray)` draws them with raylib |
| [48-stream](tutorials/library/48-stream.pl) | tier 2 | `stream`: files as streams — bytes, UTF-8 characters, lines, terms a clause at a time, and formatted text through the engine's own formatter; stdin, stdout and stderr among them; and ISO's `open/4`, `read_term/3`, `write/2` and `set_output/1` over the same table |
| [49-websocket](tutorials/library/49-websocket.pl) | tier 2 | `websocket`: RFC 6455 — the handshake's arithmetic, a frame byte by byte as the RFC prints one, masking, and a session talking to itself over loopback; a server is an httpd page that answers `websocket(Goal)`, a client is `ws_open/2` |
| [50-flowchart](tutorials/library/50-flowchart.pl) | tier 2 | `flow/chart`: a word count by a grammar, charted without running it — each predicate's modes and how it can end, a call pattern a panel, where every failure goes; the `is det` its comment promises, found broken and the goal that breaks it named; the XML an agent reads, naming each goal's line and the box the SVG draws for it; the picture cut to a depth, every builtin a box of its own that the chart does not go inside, while the XML keeps everything; and a worker thread fed down a channel: a lane for each thread, what each copies, the channel followed into the thread and its receive, and the thread nobody joins; then a question sent down one channel with the channel for its answer, followed into the thread that answers, a join that waits for a thread made in another clause, and each send tied to the receive that takes it; a clause given a name already taken, apart from its predicate's others (the `discontiguous` finding); a predicate defined twice, an error; and a file of a several-file program charted with `load(Files)`, its sibling's predicates defined |
| [51-flowdebug](tutorials/library/51-flowdebug.pl) | tier 2 | `flow/debug`: a basket total that fails, run and drawn over its chart — each call the box it is, no clause even tried for a banana nothing prices, the values that crossed by their source names, the call the failure began at; then 402 inferences seen through a window of the last 20, and a visit counter in a file replayed without a journal (a second visit, diverged) and with one (the probe's visit, the file written once); the basket's failure read back by `flow_why/2`, and when a list of squares first held a 16 (`flow_when/4`, inference 12, `is/2` making 16 of 4*4); the basket's run as text, a line a call (`txt(true)`); where its failure got furthest, where 402 inferences went (`profile(P)`), where a run's time went (`time(T)`: a sort of 20 000 one inference of eight hundred and the most time of any, at the step its call was made, and count/1's two outermost calls of 402), the whole run's own time by predicate (`flow_run_time/3`: the sort again on top, and no row for a guard), and the basket against a program that prices a banana (`flow_diff/3`: the first difference is price/2) |
| [58-distribute](tutorials/library/58-distribute.pl) | tier 2 | `distribute`: findall/3 by a pool of three threads over an embedded store, the answers once each in Prolog's order; a query that read the knowledge base as it stood when it started while another process changed it, and the same goal without a snapshot; the first error raised, as a sequential findall/3 raises it |
| [59-replicate](tutorials/library/59-replicate.pl) | tier 2 | `replicate`: a query two turns into its work, carried whole into a second store by `rep_sync/4`, the two held byte for byte by `rep_same/2`, a dump cut short refused, and the first store lost: a pool finishes the query on the replica, every answer once in Prolog's order |
| [60-outbox](tutorials/library/60-outbox.pl) | tier 2 | `outbox`: a query's turns ask for three invoices as rows of their own transactions, a dispatcher of its own delivers them, a refused delivery is given back for the next round, a dispatcher killed between a mail and its mark is followed by one that sends it again under the same key, and the same effect asked for again is the same row |
| [61-random](tutorials/library/61-random.pl) | swipl's | `random`: swipl's own file, its 16 exports each held to swipl's answers |
| [62-andpar](tutorials/library/62-andpar.pl) | tier 2 | `andpar`: Ciao's `A & B`, the two sides at once where they share no unbound variable, the answers `(A, B)`'s |
| [63-small-libraries](tutorials/library/63-small-libraries.pl) | swipl's | `option`, `gensym`, `debug` and `strings`, each read at its first call; a text as a stream (`open_string/2`, `read_string/3,5`); a flag of the program's own (`create_prolog_flag/3`) |
| [64-dicts](tutorials/library/64-dicts.pl) | tier 1 | dicts: a record with names for its fields, `P.name`, `.get/2`, `.put/2`, the predicates that do the same, rows as facts and joined by `library(dicts)`, a function of the program's own on a dict (`M.scaled(F) := ...`) |
| [65-tabling](tutorials/library/65-tabling.pl) | swipl's | `:- table`: a left recursive road map that ends, fib/2 written as it is defined, the shortest way by a mode, a left recursive grammar, a game's lost positions with `tnot/1`; and what it stands on, `reset/3` and `shift/1`, as an iterator over a tree |
| [66-attributed-variables](tutorials/library/66-attributed-variables.pl) | swipl's | goals that wait for a variable: `dif/2` in a puzzle, `freeze/2` in six queens for a tenth of the steps and in a list with no end, `when/2` in a sum asked three ways, a solver of domains in ten lines of `attr_unify_hook/2`, and what still waits said as goals by `copy_term/3` |
| [67-clpfd](tutorials/library/67-clpfd.pl) | swipl's | `library(clpfd)`: factorial both ways, SEND+MORE=MONEY, queens, a sudoku with no search written, a constraint counted as a number, a knapsack and three jobs on one machine |
| [68-recorded](tutorials/library/68-recorded.pl) | swipl's | the recorded database: a queue whose jobs are told apart by a reference, `erase/1`, `instance/2`, a key that is a compound's name, and what it means that a record is a fact of the knowledge base |
| [52-template](tutorials/library/52-template.pl) | tier 2 | `template`: text with holes — `{{ expression }}` for a value, `if`/`else`, `for` with a `loop` object and `range`, functions (`upper`, `join`, `default`, …), and a `query` that runs the program's own predicates once per solution; escaped for text, HTML, XML or JSON; a compiled template parsed once, and `template_file/3,4`; a missing name is false in a condition and an error in an output, and every syntax error names what it was reading |

**The numbering is one per library, so a gap is visible** — a library
with no `NN-name.pl` beside it is one nobody has demonstrated end to
end. A new library therefore gets a tutorial in the same commit.

### `opencv/` — twenty-three lessons of image processing

`library(opencv)`, one lesson at a time: reading and writing an image,
colour spaces, filtering and morphology, edges and contours, features and
matching, geometry, video, and the dnn module. They need `library/opencv.so`,
which `sh modules/opencv/build.sh` makes against an OpenCV 4 with dnn.

### `tensor/` — forty-two networks, three processes each

The deep end, and its own [README](tutorials/tensor/README.md) — described
under *Prolog that trains* below.

### EVERY CLAIM IN THE FIRST TWO IS A TEST

A lesson does not print what it computed. It asserts what the answer
must be, through one helper repeated at the bottom of all sixty-six
files:

```prolog
must(Label, Got, Want) :-
    (   Got == Want
    ->  format("   ~w = ~q~n", [Label, Got])
    ;   format("   ~w = ~q  BUT THIS LESSON SAYS ~q~n", [Label, Got, Want]),
        fail
    ).
```

So a run reads as a transcript and fails as a test:

```
$ ./cocolog run tutorials/basics/05-backtracking-and-cut.pl main

-- backtracking makes combinations out of nothing
   every colour with every size = [red-small,red-large,green-small,green-large,blue-small,blue-large]

-- a cut keeps only the first answer
   without a cut = [red,green,blue]
   with one = [red]

-- once/1 is a cut with a name, and reads better
   once(colour(C)) = [red]
```

**That last line did not work when it was written.** `once/1` and
`ignore/1` did not exist, and `retractall/1` was written as a
failure-driven loop — `retract(H), fail` — which retracted exactly ONE
clause in an interpreter where every builtin was deterministic, and then
reported success (retract/1 answers again since 3.28.0, as SWI's). Three bugs, found by documentation that runs, in a
language whose own suite had never needed those predicates.

## A whole test suite is a cocolog script

The tutorials are tests because a lesson that prints its answer proves
nothing. The same idea, one size up: **a whole suite is cocolog too**,
and both repositories downstream of this one now write theirs that way
-- CivV's 29 cases and The Coco's 19, the latter 551 checks in all.
Both were shell suites first, and both were converted case by case.

A case is `main/0` and **the exit code is the verdict**. `iso/2`,
`want/2` and `refuses/1` below are the suite's own prelude, three
clauses over what this repository ships:

```prolog
:- use_module('test/prelude.pl').

main :-
    iso('a transfer moves exactly what it says, both sides',
        ( world(A, B), transfer(A, B, 500),
          balance(A, X), balance(B, Y), want(X-Y, 500-500) )),
    iso('more than you have is refused',
        ( world(A, B), refuses(transfer(A, B, 2000)) )),
    checks_done.
```

```sh
./cocolog -s test/money.pl      # 0 exactly when main proved
```

`checks_done` is the reason that exit code means something: it prints
GREEN or RED and **fails on red**, so the verdict reaches whatever ran
the script without anybody parsing the output. And the check itself does
not stop the run -- a suite that halts at its first failure hides the
second.

**What the suite libraries are for.** None of them was written for this;
each was written because a suite needed it and a shell was doing it
worse.

| | |
|---|---|
| `library(process)` | `check/3` and `checks_done` -- the harness every shell suite re-implements, once. `sh/1,2`, `sh_exit/2`, `sh_atom/2`, and `shl/1,2` for a command built out of values, because cocolog has no string interpolation and the LIST is the interpolation. `proc_spawn/2`, `proc_wait/3`, `proc_stop/1` (15, a moment, then 9, and always the wait, so a case leaves no zombie for the next one), `proc_until/3` for the wait-for-the-server loop. |
| `library(thread)` | `run_isolated/2`: a proof on a **fresh machine with a fresh store**, in this process. It is what most spawning in a shell suite was actually buying -- isolation -- at none of the price. |
| `library(text)` | `re_match/2`, `re_first/3`, `re_replace/4`, `re_lines/3` -- grep and sed as clauses, over libc's own regex. |
| `library(regex)` | PCRE2: `rx_match`, `rx_first`, `rx_captures`, `rx_named`, `rx_all`, `rx_replace`, `rx_split`, `rx_escape` -- lookbehind, named groups, Unicode properties and `$1` `${name}` replacement, with atom spellings beside the code-list ones. |
| `library(os)` | `os_is/1`, `os_has/1`, `os_which/2`, `os_lib_path_var/1`. One answer on Linux and macOS, where `uname -s` and `command -v` gave two. |
| `library(kbs)` | many knowledge bases from one SCRIPT -- seed one, grind another, read both back. Every `kb_*` goal is one process-proof over the wire, deliberately: a store half exists to show a SECOND process sees the rows, and a library that proved it in-process would quietly stop making that claim. |
| `library(distribute)` | one query's search by a pool of workers: `dist_findall/4` is findall/3 run by processes against a server or threads over an embedded store, every piece reading one snapshot of the knowledge base, the answers in Prolog's order. |
| `library(replicate)` | a knowledge base, and the work suspended in it, kept in a second store: `rep_sync/3` is `cocolog dump` -- the knowledge base whole as it stood at one moment, one SNAPSHOT read -- restored into another store in one transaction; `rep_follow/3` does it again and again, `rep_same/2` compares two stores byte for byte. A replica is a state the primary had, never a mixture, and a query lost with its store finishes on it. |
| `library(outbox)` | what a turn does to the world, asked for in its own transaction and done after it: `outbox_put/2,3` (compiled in) writes a row that commits with the turn, once a key; `outbox_deliver/2,3,4` claims each row, hands it to a goal of the program's and marks it done, so an effect is made at least once and a receiver knows a second by its key. |

**What that buys, concretely.** A comparison is `Got == Want` on TERMS
rather than a string match on a process's output, and the value is the
goal's own binding, so nothing is grepped and nothing is parsed. The
label is a label rather than a `printf` format. And a case that wants
a clean slate asks for one: `run_isolated/2` per check, instead of a
whole interpreter started per check to get a store nobody had written
to yet.

**And what it does not replace.** A claim about two PROCESSES sharing a
knowledge base -- one writes, a second that consulted nothing reads it
back -- is exactly what `run_isolated/2` cannot make, because a fresh
machine in this process is still this process and this process's
connection. Those checks start a real `cocolog` and always should;
converting them would keep a suite green and delete its proof.

**cocolog's own suite went the same way, and kept the part of that
argument which was true.** It was 39 shell cases and it is 66 now --
seven `.cicili` binaries and fifty-nine Prolog scripts -- because a case
that spawned an interpreter per check paid ~120 ms to hear an answer that
takes a millisecond to compute: nineteen cases went from 361 s to 74 s in
the conversion, same checks, same pins. What did NOT move is the
objection: a case written in the language under test cannot report on an
interpreter too broken to read it, so the engine's own foundations --
terms, unification, the trail, the reader and writer, the module seam,
freeze and thaw -- stay `.cicili` programs linked against the library and
run from outside the language. And every check whose claim IS a second
process still starts one: a store written by one `cocolog` and read by
another, a server, a consult whose directive reports on stderr, a goal
that must run under something that can kill it.

## The knowledge base is a seam, not a dependency

`lib/kb.cicili` gives the clause store five function pointers. Everything above
them is written against the store and knows nothing about where clauses come
from.

| hook | when | what it is for |
|---|---|---|
| `fetch` | once per predicate, when something calls it; again after a read that failed | clauses arrive as the proof reaches them, all of a predicate or none |
| `on_assert` | a clause was added | write it through |
| `on_retract` | a clause was removed | write that through too |
| `on_dynamic` | a predicate was declared `dynamic` | a declaration is about the knowledge base, so it has to outlive the process |
| `warm` | `listing` | name every predicate the knowledge base holds, without fetching any clauses |

`on_assert` and `on_retract` both rewrite the WHOLE predicate. Clauses are
stored by ordinal, and `asserta` puts one at the front — which changes the
ordinal of every clause after it — so writing back only what changed would
leave two clauses both claiming to be first. O(n) per assert, and always right.

Always right only over a predicate read whole, which is why a read that failed
is all-or-nothing and raises (2.11.1). Through 2.11.0 a row the backend could
not read was passed over, the predicate answered with the rest, and the next
write rewrote it from that copy, so the database lost the row. Now the read
keeps nothing of what it got, the next call asks again, and every reader of
the predicate (a call, `clause/2`, `predicate_property/2`, `listing`,
`abolish/1`, `retract/1`) raises
`error(resource_error(knowledge_base), context(Name/Arity, Why))`, or
`resource_error(memory)` when memory is what ran out. An `assertz/1` raises it
too, before it touches the predicate, and a consult reports it and goes on.

`warm` exists because the laziness that makes a shared knowledge base
affordable also means a fresh interpreter knows of no predicate it has not
already reached: `listing` asking what there is would answer "nothing", which
is true of the store and false of the knowledge base. It interns names and
declarations only — what the clauses ARE is still nobody's business until
somebody calls one.

That is four arrangements from one interpreter:

* **local** — no hooks. Everything in memory. The default: naming `--kb`,
  `--host` or `--tcp` chooses the server instead.
* **Zigurat** — `lib/zigurat-kb.cicili`. All five, over the wire. Machines
  suspend and resume here.
* **embedded** — `--embed [DIR]` (a bare `--embed` opens `./KB`). The same
  five hooks — `lib/zigurat-kb.cicili` again, its wire swapped for
  `embed/embed.cicili`: the same eighteen procedures the server offers,
  in-process over the Cicili MVCCS engine. No server, no socket, and
  machines suspend and resume here exactly as they do over the wire.
* **Zeytun** — `lib/zeytun-kb.cicili`. `fetch` and `warm`, over HTTP, for an
  interpreter that cannot open a socket to the binary port.

The HTTP backend deliberately does not write. One HTTP request is one
transaction; a machine is a header row plus a row per chunk, and over HTTP
those would be separate transactions with no way to roll the first back when
the third failed. Reading is another matter, so `listing` over HTTP shows
exactly what `listing` over the binary protocol shows.

## Modules: a bridge between C and Coco

A module carries predicates written in Cicili and clauses written in Prolog, and
a program cannot tell which half a predicate came from. `lib/solve.cicili` holds
two null function pointers and consults them; `lib/module.cicili` fills them in.
A cocolog built without a single module is the cocolog that existed before
modules, because the hooks stay null.

A goal is tried as a control construct, then a core builtin, then a module
predicate, then the knowledge base — so a module can add to the language but
cannot redefine `is` underneath a program, and is not shadowed by a clause
somebody asserted.

Five ship compiled in, and they are deliberately spread across the range.
**Files** is seventeen predicates in C and five in Prolog, because a file
system is a syscall away. **Lists** is thirty-odd in Prolog and seven in C,
because `member/2` and `permutation/2` must answer *many times* and a module's
C half cannot — it has no access to the choice stack, so a nondeterministic
predicate belongs in the Coco half where the engine provides the choice points
and a frozen machine can be thawed elsewhere and go on backtracking through it.
**Apply** has no C half at all. **Builtins** is the ISO core cocolog was
missing — `findall/3` and its family, `between/3`, the atom and term
predicates, `clause/2`, `current_predicate/1`, `predicate_property/2`,
`format/1,2,3` and `code_type/2`. **DCG** is one C predicate and three
clauses.

A float is written as SWI-Prolog writes it — the fewest digits that read
back as the same double, `0.30000000000000004`, `1.0e+22`, `1.0Inf` — so it
survives the text of the store, a channel or `term_to_atom/2` bit for bit
(1.10.28; through 1.10.27 it was `%.15g`, and `0.1+0.2` came back `0.3`).
And a refused allocation raises `error(resource_error(memory), _)`, which a
`catch/3` takes and recovers from, where it used to end the run.

Every one of them is checked by running the same Prolog program under `swipl`
and under `cocolog` and comparing the output byte for byte — the only kind of
compatibility claim that cannot be fooled by its author. It has caught five
things that would otherwise have shipped looking right.

**MODULES.md** is how to write one.

### Two tiers, and which one a thing belongs in

**TIER 1 — always present, and no `use_module` needed.** Registered before
the first goal runs: the five above plus `library` and `zigurat`, the
eight of SWI's own that are vendored in `lib/swipl` and read from disk at
start-up, and since 2.8.0 `async` (`library/async.pl`, cocolog's green
threads, loaded from the binary's library path at start-up: async
coroutines are on by default). They are part of Prolog here, not an
optional extra — a program that must say `use_module(library(assoc))`
before it can use an association list is doing the interpreter's
bookkeeping. **So an import for any of the sixteen is a line that does
nothing**, and so is one for `library(error)`, whose predicates are
builtins; nothing in this repository needs one.

**TIER 2 — on the library path, loaded when asked.** `$COCOLOG_LIBRARY`
first, then `./library`, then `library/` and `lib/swipl/` beside the
BINARY — found through the binary's own path (`/proc/self/exe`, and
`_NSGetExecutablePath` on macOS), so an installed cocolog finds its
own libraries and a cocolog run inside somebody else's tree does not prefer
theirs.

**`$COCOLOG_LIBRARY` IS A LIST**, colon-separated like `PATH`, so your own
modules go beside the shipped ones rather than instead of them:

```sh
export COCOLOG_LIBRARY=/opt/my/modules:/opt/vendor/prolog
```

The suite puts its own `library/` in front of it rather than replacing it,
and The Coco's `test/config.sh` keeps it too, so `COCOLOG_LIBRARY=/opt/my/modules make
test` works in both. What ships always comes first: a suite that let
somebody else's `library(httpd)` win would be green about somebody else's
code.

| | | |
|---|---|---|
| `library(tcp)` | `.so` | sockets: listen, connect, accept, read, write — TCP, and Unix domain sockets as `unix(Path)` where a port stands |
| `library(thread)` | `.so` | threads that share nothing, channels that copy |
| `library(curl)` | `.so` | an HTTP client, over libcurl; `unix_socket(Path)` sends a request down a socket file, as `curl --unix-socket` does |
| `library(bigint)` | `.so` | arbitrary-precision integers |
| `library(torch)` | `.so` | libtorch: tensors, nets, training, GPU |
| `library(tensorflow)` | `.so` | TensorFlow's C library as the second backend of the `tensor_*` predicates, behind `tensor_execution(tensorflow, eager\|graph, cpu\|cuda\|auto)` |
| `library(http)` | `.pl` | HTTP/1.1 as a DCG over the bytes tcp gives back |
| `library(httpd)` | `.pl` | a server whose pages are clauses, with a worker pool, on a port or a socket file (`httpd_serve(unix(Path), Options)`) |
| `library(websocket)` | `.pl` | RFC 6455: a client (`ws://`, also over a socket file with `unix_socket(Path)`, and `wss://` over `library(tls)`), and the server half as an httpd page |
| `library(json)` | `.pl` | a term as JSON, and JSON as a term |
| `library(xml)` | `.pl` | the same for XML |
| `library(html)` | `.pl` | the same for HTML |
| `library(stream)` | `.so` | files as streams — bytes, text and terms — and ISO's stream predicates (`open/4`, `read_term/3`, `set_output/1`, …) over them |
| `library(ray)` | `.so` | raylib: a window, 2D and 3D drawing, text, textures, the keyboard and mouse — the game loop is a Prolog predicate |
| `library(clay)` | `.so` | Clay's flex-box layout: a user interface as a term, laid out into render commands |
| `library(clay_ray)` | `.pl` | Clay's render commands drawn through `library(ray)` |
| `library(opencv)` | `.so` | OpenCV 4: images, filters, contours, the DNN module |
| `library(numpy)` | `.so` | numpy arrays over numpy's C API |
| `library(tensor_expr)` | `.pl` | tensor arithmetic as an expression — `L := mean((X matmul W + B - Y) ^ 2.0)` — turned into `tensor_*` goals |
| `library(flow/chart)` | `.pl` | a predicate drawn from the query down to the C it reaches, without running it: modes, determinism and where each failure goes, grammar rules as the predicates they are; an SVG for a person and an XML for an agent, every goal with its file, line and column; where the code runs -- a lane for each thread, pool, isolated proof, crew and httpd pool, and what crosses between them: what a spawn copies and what comes back, joins, channels and thread handles followed wherever the program takes them, to each send, receive and join, the k-th send tied to the k-th receive where that order can be read, `cowork_map/3`'s jobs a row each and an httpd server with no pool running its pages here, locks, child processes, writes to the knowledge base; and what is wrong, and where -- unknown procedures, calls the engine refuses unbound, left recursion, clauses never tried, determinism promises not kept, threads never joined, locks kept on a way out, a lane reading what only another writes, the clauses of a predicate not together in the file, and a predicate defined twice (a later place repeating an earlier one's clause, or one an earlier fact covers) -- printed as a compiler's diagnostics (`cocolog -s tools/flow/chart.pl -- SPEC FILE BASE`, with `load=FILES` for a program's other files, whose predicates then count as defined, and `progress=S` for a line on stderr every S seconds of a long chart) |
| `library(flow/debug)` | `.pl` | what a query DID, drawn over its flowchart: run untraced to a window and recorded there (`'$trace_window'/4`), each call matched to its box, the path heavy, failures red, an exception purple, every value that crossed into a named variable on a numbered disc; `view(tree)` for the calls themselves; `journal(true)`: the probe journals every call that reaches the world and the replay is answered from it, sees what the probe saw and does none of it again; why a run failed read back (`flow_why/2`: each failed call of the program's own, each clause it tried, down to the calls that failed with nothing to say why), and WHEN something first held (`flow_when/4`: a bisection over runs stopped part way and asked there); an SVG for a person and the chart's XML with a `<run>` for an agent, and the run as text, a line a call (`txt(true)`); the chart built once for a program and kept (`cache(Dir)`), the run's XML then its `<run>` alone; the program run over a store (`embed(Dir)`, `kb(Name)`); where a failed search got furthest (`flow_why_furthest/2`), where the inferences went (`profile(P)`), and two runs compared, the same inputs answered differently, deepest first (`flow_diff/3`); from a shell too (`tools/flow/debug.pl`) |
| `library(main)` | `.pl` | SWI's `main/0`: an entry point, and argv as option terms |
| `library(astar)` | `.pl` | A* shortest paths over a graph given as two goals |
| `library(hex)` | `.pl` | hexagonal-grid arithmetic |
| `library(template)` | `.pl` | text with holes: values, conditions, loops, ranges and queries, escaped for text, HTML, XML or JSON |
| `library(cowork)` | `.pl` | a crew of worker threads that outlives a turn |
| `library(llm)` | `.pl` | a language model as a goal: a chat completion over `library(curl)` and `library(json)` |

The cryptography libraries have a table of their own below, and
`library(process)`, `library(text)`, `library(os)` and `library(kbs)` are in
the test-suite section above.

**A thing belongs in tier 2 when its dependency should not be everybody's**,
and that argument moved three modules out of the binary. `tcp` was swept
into `cocolog.c` by the Makefile's wildcard; `torch` and `bigint` were
objects in the link reached through weak symbols, so **every link needed
libtorch and libCore** for two modules most programs never call. The binary
went from 936 KB to **585 KB** and `ldd` shows no torch at all.

## Grammars, and code borrowed rather than written

`-->` works, and so does everything built on it. The translation lives in
`lib/dcg.cicili` and runs where a file is read, as swipl's does (3.13.0):
`assertz((a --> b))` stores the clause of `-->/2` it is given, and a running
program translates a rule with `dcg_translate_rule/2`. Through 3.12.0 it ran
inside `coco_assert`, so an asserted rule was translated too, where swipl's is
not.

It is **written, not copied**, and gives what SWI's own `boot/dcg.pl` gives:
that file is half source-position terms, machinery cocolog's reports do not
need; what is left once they are removed is short enough to write, and writing
it keeps third-party code out of the core. test/files/dcg_translate.pl holds
the two to each other, line for line.

Eight of SWI's libraries **are** copied, byte for byte, under their own
BSD-2 headers, in `lib/swipl/`: `assoc`, `pairs`, `ordsets`, `yall`,
`aggregate`, `ugraphs`, `dcg/basics` and `dcg/high_order`. Nothing in them
is edited, and all eight are read at start-up rather than on demand —
measured free, 469ms bare against 459ms with all of them, inside the noise
of a start-up dominated by the embedded store. Instead the things they needed
were built here — the soft cut `*->`, `code_type/2`, `must_be/2`,
`format/1,2,3` with its `codes(H,T)` sink, `with_output_to/2`,
`ord_intersection/3` and `ord_subtract/3`, and acceptance of the `:- module`
and `:- use_module` lines a library file starts with. `test/files.pl`
consults those very bytes into cocolog and runs the same test file under SWI,
and the two agree exactly.

```sh
cocolog --local run lib/swipl/dcg_basics.pl my_grammar.pl main
```

cocolog has one namespace, so `:- module/2`'s export list is ignored and a
vendored file's private predicates are callable. That is a real difference, not
a shim; `lib/swipl/README.md` records it along with the provenance and
checksums of both copies.

## A server whose pages are clauses

Zeytun serves a knowledge base over HTTP and is C++; it answers with rows.
`library(httpd)` answers with whatever a clause can compute, **in the same
process that holds the store** — so a page sees the knowledge base directly,
with no protocol in between, and two cocolog instances can talk to each other
in Prolog rather than in JSON about Prolog.

```prolog
%% pages.pl -- the pages, as clauses
httpd_page('/hello', _, reply(200, [], 'hello, world')).

httpd_page('/stock', _, reply(200, [], Body)) :-
    stock(widget, N),                       % a clause ANOTHER PROCESS wrote
    atomic_list_concat(['widget ', N], Body).
```

```prolog
%% server.pl
:- use_module(library(httpd)).
:- use_module('pages.pl').                  % as a MODULE, not a consult

main :- httpd_serve(8080, [root('./public'), workers(4)]).
```

**The pages are a MODULE and that is not style**, it is the one thing a
worker pool asks of the program above it. A worker answers each request as
an isolated proof with a fresh store, and a fresh store is filled from the
process-wide module registry that `use_module` writes — so a page consulted,
asserted, or written straight into the file you hand to `cocolog run` lives
in the parent's store and no worker ever finds it. The failure is a plain
404. `workers(0)`, the default, serves such a page perfectly well, which is
exactly how this is easy to meet in a demo and lose the moment a pool is
added.

The sockets are `library(tcp)`'s C, the parse is `library(http)`'s grammar,
and everything between them — routing, path safety, content types, keep-alive,
the loop — is Prolog, where it can be read and tested a predicate at a time.

**The port may be a socket file** (2.4.0): `httpd_serve(unix('/run/app/http.sock'),
Options)` serves behind nginx's `proxy_pass http://unix:/run/app/http.sock;`, or
to whoever may open the file, and nothing above the transport knows — pages,
keep-alive, the pool and websocket pages are the same. `library(tcp)` makes the
file; a leftover of a server that died without closing it is replaced, but only
once a connect to it is refused, so a live server's file is never taken and a
regular file of that name is never touched; and the listener's close removes the
file, while the name is still the socket it bound. The clients reach one the way
`curl --unix-socket` does, the URL naming the Host header and the path:
`curl_get('http://localhost/status', [unix_socket(Path)], S, B)`, and
`ws_open('ws://localhost/chat', WS, [unix_socket(Path)])`. `tls(...)` is refused
on a socket file, whose permissions are its access control.

**`workers(N)` is a pool over `library(thread)`.** One thread accepts and
posts connections down a channel; N workers each take one and hold it for the
whole conversation. That split is the design: accepting is the one thing that
*must* be serialised, and it is also the one thing that costs nothing.
Measured — one slow page 372 ms; four at once, one connection at a time,
**1 365 ms**; the same four through four workers, **419 ms**. The pool is not
faster at one request; it is what stops one slow request holding every other
client.

**Each request is its own turn**, which is what makes a pooled server correct
rather than merely parallel. A worker's goal runs for the life of the server
and a store *caches*, so two workers answering writes would hold two divergent
pictures of the same predicate and the second commit would overwrite the
first. Measured, before the fix: three sequential POSTs through a pool of
three left **two** facts in the database. So a request runs as an isolated
proof — fresh machine, fresh store, fresh database connection, one commit at
the end, a rollback if it broke.

**THE ATOM TABLE IS NEVER RECLAIMED, and a server that runs for a long time
should be set up knowing it.** An atom's id is written into every cell that
names it and into every frozen machine, so an atom lives as long as its
machine does. `library(http)` makes atoms of a request's path, its query keys
and values and its header values — measured, **five new atoms a request**
whose path, query and headers have not been seen before. Under `workers(N)`
each connection is parsed and answered on a fresh machine, and its atoms go
when it does. Under `workers(0)`, the default, every request is parsed on the
serving machine, so a server that clients can send ever-new paths to grows by
those atoms for as long as it runs (`statistics(atoms, N)` shows it). **A
long-running public server should use a pool**, even a pool of one.

**A page can answer `websocket(Goal)` instead** (`library(websocket)`, RFC
6455) and is handed the connection: httpd checks the handshake whole, sends
the 101, and `call(Goal, WS)` runs for as long as the session lasts —
`ws_receive/2` and `ws_send/2` over messages in SWI's shapes (`text(T)`,
`binary(B)`, `pong(D)`, `close(Code, Why)`), with pings answered by the
library on the way. Every conversation ends with `close(Code, Why)`, whoever
ended it — the peer, this side failing it (1002, 1007, 1009), or the
connection lost (1006) — so a session loop has one way out to test for:

```prolog
httpd_page('/echo', _, websocket(echo)).

echo(WS) :-
    ws_receive(WS, M),
    ( M = close(_, _) -> true ; ws_send(WS, M), echo(WS) ).
```

A session goal that returns with the conversation open is closed for it,
1000, and one that throws, 1011. A session holds its connection while it
lasts, so a server with sessions wants `workers(N)`. The client is one call,
`ws_open('ws://host:8080/echo', WS)`, or `wss://` over `library(tls)`. The
handshake's SHA-1 and base64 are clauses too, so `ws://` needs no ZiguratIP.

## Cryptography and a CA, imported rather than rewritten

ZiguratIP already carries a hand-written RSA, AES, the SHA family, a DER
encoder and an X.509 implementation with a `ca` tool over it. cocolog
now speaks all of it, as five tier-2 libraries with prefixes of their
own:

```prolog
?- use_module(library(sha)),
   sha_hash(sha256, abc, H).
H = ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad.

?- use_module(library(x509)), use_module(library(der)),
   x509_public_key('ca.crt', K),
   der_wrap(48, K, Spki),
   der_decode(Spki, sequence([Alg, bit_string(Bits)])),
   der_decode(Bits, sequence([integer(Modulus), integer(Exponent)])).
Alg      = sequence([oid('1.2.840.113549.1.1.1'), null]),
Modulus  = '13455941168279...'   % 617 decimal digits
Exponent = '65537'.
```

The certificate came out of C++ and the modulus was read in Prolog.

| | is | needs |
|---|---|---|
| `library(sha)` | SHA-1/224/256/384/512 and HMAC | a built ZiguratIP |
| `library(aes)` | AES-128/192/256, CBC and ECB, PKCS #7 | a built ZiguratIP |
| `library(der)` | DER as terms, both directions | **no cipher at all** |
| `library(x509)` | the whole `ca` tool, plus sign/verify/encrypt/decrypt | a built ZiguratIP |
| `library(ca)` | clauses only: roots, enrolment, and authorisation | — |
| `library(tls)` | a secure connection, mutually authenticated | a built ZiguratIP |

**THE SPLIT IS ARITHMETIC, GRAMMAR, POLICY.** Arithmetic is bound and
never rewritten — a Prolog RSA is not merely slow, it cannot be made
constant-time, so a private-key operation would leak by timing. Grammar
is Prolog: `library(der)`'s C++ half knows one tag-length-value, and
walking a sequence of them is a two-clause recursion. Policy is clauses,
which is the part that is better here than in any C++ stack:

```prolog
ca_may(Subject, Action) :-
    ca_grants(Subject, Grant),
    ca_covers(Grant, Action), !.

ca_covers(G, A) :- G == A, !.
ca_covers(G, A) :- atom_concat(G, '.', P), atom_concat(P, _, A).
```

**A CERTIFICATE BECOMES CLAUSES.** An issuer may write a list of
permissions into a certificate — ZiguratIP's own OID arc — and they mean
nothing to the certificate: they are matched by whoever cares. So
`ca_load/1` turns a signed document into `ca_holder/2` and `ca_grants/2`
facts, which are ROWS, which means another process can ask. A gateway
loads what it trusts at start-up and every later authorisation is a
query against the store rather than a signature check against a file.

**KEYS ARE FILES, NOT TERMS**, and that is the one decision to preserve.
A private key read into an atom would be on the heap, in the trail, in
every copy a channel made of the term holding it, and in the knowledge
base the moment anything asserted it. This project's whole claim is that
a clause is a row somebody else can read; a signing key is the one thing
that must never become one.

### Four transports, named

```sh
cocolog --tcp   --kb main            # the binary protocol, in the clear (2160)
cocolog --tls   --kb main --cacert ca.crt                     # encrypted
cocolog --tls   --kb main --cacert ca.crt --cert me.crt --key me.key
cocolog --http  --host NAME          # Zeytun, plain HTTP (80)
cocolog --https --host NAME          # Zeytun over TLS (443)
```

**`--tls` keeps the port and `--https` changes it**, and that asymmetry
is ZiguratIP's: `SERVER/TLS_MODE: TRUE` changes *what is on* 2160, while
80 and 443 are two ports.

**A client certificate is optional, and mandatory for permissions** —
which sounds contradictory and is not. `SERVER/TLS_CLIENT_AUTH` takes
REQUIRED (the default), OPTIONAL or NONE, so the two `--tls` lines above
are both real arrangements; the server decides which one it will accept.
What a certificate is *required* for is `SECURITY/PERMISSIONS_MODE`.
ZiguratIP identifies every TLS peer, certificate or not — one without a
certificate is identified with an empty subject and an empty permission
set — and `Globals::permits` allows everything only to a peer that is
**not** identified, which is to say a plain connection. So:

| connection | `PERMISSIONS_MODE: TRUE` reaches |
|---|---|
| plain (`--tcp`) | everything — unidentified |
| `--tls`, no `--cert` | **nothing** — identified, no permissions |
| `--tls --cert --key` | what the certificate grants |

Turning TLS on is what turns access control on. The permission list is
the one `library(ca)` reads out of a certificate, on the other side of
the same seam.

When the server wants a certificate and the run has none, the refusal
arrives as an alert on the first read rather than as a failed handshake —
TLS 1.3 does not look at the client until the client has finished
talking — and cocolog reports it in those words:

```
cocolog: no server at HOST:2160 -- read failed: tlsv13 alert certificate
required -- this server wants a client certificate: --cert and --key
```

The hostname is checked, not just the chain, on both. `--insecure` turns
that off and says so on stderr every time.

**`--port PORT` is deprecated**, and still works: it is exactly `--tcp
PORT`. It named a number back when there was one transport; there are
four now and each says *which* as well as *where*. Nothing warns — the
flag is a spelling, not a mistake, and a line on stderr every run would
land in the output of every script that pipes cocolog.

#### It changes the link, and nothing above it

The strongest thing this client can say was measured somewhere else. **The
Coco** — which is written in cocolog and treats it as frozen — runs its
three consensus rungs over `--tls`: proof of authority, proof of history,
proof of stake, three federated nodes sealing and gossiping and
re-verifying, a fork opened and closed by rule, a spine verified in
parallel segments, a stake-weighted vote to finality. All seventy-eight
of its verdicts come back **byte for byte identical** to the plaintext
run, including the three attacks that are supposed to succeed.

That is the point rather than a footnote. Every law those rungs enforce
is about *content* — a hash recomputed, a signature checked against a
published key, a tick count re-run, a quorum weighed against rows — so
none of them can be improved by encrypting the link, and none should be.
Their suite makes an attacker arrive over a **verified** TLS connection
to the same store the honest nodes use, and checks she is refused exactly
as before: **an authenticated peer is not a trusted one.**

### And the connection itself: `library(tls)`

The certificates are for something. `library(tls)` is `library(tcp)` with
a handshake in front of it — real OpenSSL underneath, TLS 1.2 at the
lowest, ECDHE and AEAD and `!kRSA` so static key transport cannot be
negotiated at all:

```prolog
?- Creds = [ certificate('node.crt'), key('node.key'),
             authority('ca.crt') ],          % client_auth(required) by default
   tls_listen(9443, S),
   tls_accept(S, 15000, Creds, Conn, Peer),
   tls_peer_subject(Conn, Who),
   tls_peer_permissions(Conn, Granted).
Peer    = '127.0.0.1:34844',
Who     = 'C=IR, O=Coco, CN=alice, emailAddress=alice@example.org',
Granted = [read, 'ledger.write'].
```

**THE PERMISSIONS ARRIVE WITH THE HANDSHAKE.** They were written into
alice's certificate by an issuer, checked against the authority before a
byte moved, and handed over as a list. So a server does not authenticate
its peer — that already happened — and what is left is authorisation,
which is a rule:

```prolog
serve(Conn) :-
    tls_peer_permissions(Conn, Granted),
    (   member(G, Granted), ca_covers(G, 'ledger.write')
    ->  apply_the_write(Conn)
    ;   refuse(Conn) ).
```

**"cocolog has no stream layer" was the wrong objection**, and this is
the correction. `Zigurat::tlsstream` is a C++ iostream and there is
nothing here to hand one to — but nothing has to be. The stream stays
inside the module and what crosses into Prolog is an index into a table,
exactly as `library(tcp)` does with a descriptor.

**A refused handshake FAILS rather than raising.** A stranger, a
certificate this authority did not sign, and nobody arriving inside the
timeout are all ordinary answers; `tls_why/1` says which. A server that
raised would stop serving everybody else because one impostor knocked.

`test/tls.pl` raises a server and runs three clients at it as separate
processes — enrolled, impostor, browser — because a handshake is between
two ends that do not share memory.

### HTTPS: a server whose pages are clauses, over TLS

One option, and only the transport changes:

```prolog
httpd_serve(9443, [ tls([ certificate('node.crt'),
                          key('node.key'),
                          authority('ca.crt') ]),
                    workers(4) ]).
```

A connection became a tagged term — `plain(S)` or `secure(S)` — and five
predicates dispatch on it. Routing, keep-alive, the path rules and
`httpd_answer/3` are the same code on both, so HTTPS cannot drift away
from HTTP by being maintained separately.

**And a page knows who is on the connection.** The handshake settled it
against the authority before a byte moved, and it arrives as two
synthetic headers a page reads like any other:

```prolog
httpd_page('/ledger', Request, reply(200, [], 'write applied')) :-
    http_header(Request, 'Tls-Peer-Permissions', Granted),
    atomic_list_concat(Gs, ',', Granted),
    member(G, Gs), ca_covers(G, 'ledger.write').
```

**The client's own `Tls-Peer-*` headers are stripped first, on both
transports.** A server that merely added its own would leave two, with
the client's first — the standard reverse-proxy hole. On a plain
connection they are stripped and not replaced, so a page that trusts
them is closed to port 80 by construction.

`test/crypto.pl` holds them to FIPS 180, RFC 4231, NIST SP 800-38A and
DER's own worked examples, then issues a certificate for real — key,
request, issuance, validation, signature, verification: 74 checks.

## Concurrency: share nothing, copy the term

`library(thread)` is threads and channels, and the shape is the one the
`swarm` command already had: **a thread gets its own machine, store and
engine.** A cocolog machine is an unguarded heap, a trail and an atom table;
two threads proving goals on one would corrupt it in a millisecond, and
locking at that level would be neither correct nor fast.

```prolog
?- channel_new(Ch),
   thread_pool(4, worker(Ch), Ids),
   channel_forall(Ch, [T]>>handle(T)),
   thread_join_all(Ids).
```

**So a channel copies**, in canonical text — the same form the database
already stores clauses in, quoted and with operators ignored, so a term reads
back on a machine that never ran the same `op/3`. Two machines cannot share a
heap cell, so a term crossing between them is copied whatever the mechanism;
text is the copy this interpreter already trusts.

Measured: four threads doing four times the work of one took **1.7×** the time
on four cores, and eight senders put 800 terms through one channel with all
800 arriving.

## Documents: a term as JSON, XML or HTML, and back

`library(json)`, `library(xml)` and `library(html)` go both ways, and all six
halves are DCGs — a grammar that emits is the format written down, readable a
clause at a time. There is no C in any of them.

```prolog
:- use_module(library(json)).
:- use_module(library(html)).

?- json_atom(json([name-'Ada', ok- @(true), xs-[1,2]]), A).
A = '{"name":"Ada","ok":true,"xs":[1,2]}'

?- json_parse('{"a":[1,true]}', T).
T = json([a-[1, @(true)]])

?- html_atom(element(p, [class=note], ['a < b']), A).
A = '<p class="note">a &lt; b</p>'

?- html_parse('<ul><li>one<li>two</ul>', T).
T = [element(ul, [], [element(li,[],[one]), element(li,[],[two])])]
```

Which makes a page that answers JSON one line longer than a page that answers
text — in the pages module, beside the others:

```prolog
:- use_module(library(json)).

httpd_page('/api/stock', _, reply(200, ['Content-Type'-'application/json'], Body)) :-
    findall(json([item-I, n-N]), stock(I, N), Rows),
    json_atom(json([stock-Rows]), Body).
```

    $ curl localhost:8080/api/stock
    {"stock":[{"item":"widget","n":7}]}

**They throw rather than guess.** An unbound variable is not `null`; `foo(1)`
is not `"foo(1)"`; `@(maybe)` is not a literal; `<br>text</br>` is not markup;
an integer past 64 bits is refused rather than wrapped, because
`number_codes/2` answered -1 for a twenty-digit literal without complaining
(it fails since 1.8.50) and a silently wrong balance is the worst thing a JSON
parser can do. Every
refusal names the term.

**A code list is a list, and `str/1` is the way out.** `double_quotes`
defaults to `codes`, so `"hello"` *is* `[104,101,…]` and nothing in the term
says which you meant. There is a string type now, and it does not retire the
rule: a program that never set the flag still hands these libraries lists,
and a list is what has to be unambiguous. Guessing is how a JSON array of byte values
silently becomes a word, and how `element(p,[],["hello"])` becomes
`<p>104101108108111</p>` — which is what an earlier draft of `xml.pl` did,
and why there is a case for it.

**The round trip is the real test.** Write a document, read it, write it
again, compare the two texts: a reader and a writer that disagree about the
same bytes are worse than either alone, and no amount of hand-written
expectations on each half finds a disagreement between them.

Where the three differ from each other, the *languages* differ. XML
self-closes an empty element and HTML's void elements close by being
themselves. XML 1.0 forbids `--` in a comment outright, HTML5 ends on `-->`.
`xml.pl` indents element-only content and `html.pl` has no indent option at
all, because whitespace between two inline elements is a rendered space.
An unknown entity is an error in XML and text in HTML — which is what makes
`AT&T` render as `AT&T`.

**There is no DTD, and that is the XXE answer.** `xml.pl` skips the DOCTYPE,
internal subset and all, and has no code that could open a file or a socket:
the whole external-entity family is structurally impossible rather than
defended against.

**`html.pl` is not an HTML5 tree builder**, and says so. It handles void
elements, `script`/`style` as raw text, optional end tags, misnested end tags,
case-insensitive names, unquoted and bare attributes, and a `<` that begins no
tag. It does not do implied `<html>`/`<head>`/`<body>`, foster parenting or the
adoption agency — a half tree builder is worse than none, because it produces a
tree that looks right and quietly is not the one a browser built.

The one security-shaped check in the three is `</script`, in any case, inside a
`script` element — the only place where escaping is *not* the answer, because
`a < b` must reach the JavaScript parser as `a < b`.

## What is stored, and how

**Clauses are text** — the canonical written form, which the reader reads back.
The writer and the reader are tested against each other, so the round trip
loses nothing, and text buys three things a binary encoding would not: a person
can read the table, a Parsi procedure can search it, and the schema is not tied
to the cell layout. Change a tag in the interpreter and every clause already in
the database still loads.

**Machine state is an opaque blob**, in chunks of 4000 bytes. A `Text` is
documented at 65535 and the wire agrees, but a row has to fit in a page: with
an 8192-byte page a `Text` of 8000 stores and one of 8192 comes back
`allocation overflow`. Measured, not guessed. A new store is on 65536-byte
pages since cocolog 1.10.0 and ZiguratIP 1.0.0, and 8192 was the default
before; 4000 still fits a store made then.

**Model parameters are doubles**, in `cocolog::tensors` — a table of one
`Vector<Double>` field, each row's id columns saying which tensor it belongs
to and `seq` which piece, 512 doubles to a piece for the same
row-fits-in-a-page reason. `model_save`/`model_load` use it wherever the
arrangement can (the server; the embedded store, whose Cicili engine
carries the same rows through its own vector column; over HTTP the tensor
page serves it back **paged**, `from` and `limit`, the elements travelling
as the IEEE bits of the double so nothing rounds) and fall back to the
older clause chunks where it cannot — `--local` by nature. The spec stays
a clause either way, so `torch_model(Name, _)` is still the question a
poller asks.

**Thawing is two steps, in order**: thaw the machine, which rebuilds the atom
table exactly as it was, *then* load the knowledge base, whose clauses intern
against that table. The other order leaves the store's cells referring to atom
ids the thawed heap does not agree with.

**A running query keeps ISO Prolog's logical update view, as swipl does**: a
call sees the clauses that stood when it began, whatever is asserted or
retracted while it is open, and a NEW call sees them as they are. `( q(X),
write(X), nl, retract(q(1)), fail ; true )` over `q(1). q(2). q(3).` prints 1,
2 and 3, and `forall(q(X), retract(q(X)))` over five clauses leaves none --
swipl 9.0.4's answers; through cocolog 2.2.5 a retry read the live clause list,
and they printed 1 and 3 and left two. A clause retracted under an open call
is marked dead where it stands, seen by the calls that were open and by no
other, and taken out once no call is open on its predicate; an asserted one
lies past the end every open call began with. `test/files/update_view.pl`
holds 34 cases to swipl's text. **retract/1 and clause/2 walk the same view**
since 3.28.0, as swipl's: `findall(X, retract(q(X)), L)` takes `[1,2,3]`,
a clause one of them retracted since it began is still an answer, and one
asserted is none (`test/files/retract_view.pl`, 42 cases).

**And a resumed machine runs on the knowledge base as it is.** A frozen
machine records no revision of the knowledge base, on purpose: the base is
shared, and other machines may use and change it while this one is frozen.
A choice point part way through a predicate remembers it by name and arity,
the next clause to try and how many clauses the call may try, both counted
among the LIVE clauses, because the base a thaw reloads holds no others. An
embedded store that no other machine uses then resumes where the freeze
stopped, but for one thing a run never frozen does: a clause retracted AHEAD
of an open call is gone from the store, so the thawed call does not meet it.
Where another machine did change the base, a clause retracted, or asserted in
front, under a suspended machine resumes it at the wrong clause.

## Cicili, used as a Lisp

The interpreter is not C in parentheses. The macro layer does the work a
handwritten interpreter would repeat:

* **The cell tags are one table.** `*cell-tags*` in `lib/term.cicili` emits the
  C enum, the constructors and the testers, and because the macros know the
  numbers at expansion time `(coco-tag-is REF c)` folds to a comparison against a
  literal.
* **The operator table is read by both halves of the grammar.** One
  `*operators*` list emits the reader's lookups and the writer's, so they cannot
  disagree about an operator.
* **The lexer is written in characters and compiles to numbers.** Cicili has no
  character literal, so `(coco-ch-between c "a" "z")` becomes `c >= 97 && c <= 122`
  at expansion time and the reader stays readable.
* **Builtins are a table.** `*builtins*` emits the dispatcher grouped by arity,
  so a goal of arity 3 is never compared against a builtin of arity 1 and the
  dispatcher cannot fall out of step with the table.
* **Terms can be written as terms.** `(coco-term m (append (splice xs) (cons 1 nil) ?Rest))`
  expands to the heap construction, reservations and fixups — the dance every
  hand-written term repeats, written once.

## Two things about Cicili worth knowing before writing any

**A string literal is raw.** It reaches C untouched, which is why `"\n"` is two
characters in the source and a newline only after the C compiler sees it.

**A string may not end in a backslash.** The reader decides where a literal
stops by asking whether the previous character was one, so the closing quote of
`"/\\"` is read as escaped, the reader runs on into the rest of the file, and
every string after it is read as code. The failure surfaces hundreds of lines
later as `Package +-*/\^<>=~ does not exist`.

## Twelve interpreters, four states

```console
$ cocolog -s test/groups.pl
twelve interpreters, three per machine
starting four machines
ok   state-a produced its full answer set   ancestor(tom,ann) ... ancestor(tom,zoe)
ok   state-a answered nothing twice         0
...
     turns: a1=6 a2=4 a3=7
     turns: b1=4 b2=4 b3=4
     turns: c1=10 c2=10 c3=10
     turns: d1=11 d2=7 d3=12
ok   all three interpreters of group a took turns
ok   no machine left suspended              0
GREEN: 0 failure(s)
```

Twelve `cocolog work` processes against one server, three per machine. Each
machine produces its full answer set exactly once however many workers produced
it, and every member of every group does some of the work.

`test/ruler.pl` is the other half of the claim: one interpreter asserting a
program clause by clause while eight others query the same knowledge base, and
none of them may ever answer something the finished program cannot prove.

**One decision does most of the work, and it is about isolation.**

`cocolog::machine_claim_named` is a read followed by a write of the row it read
— find an idle machine, then mark it as one worker's — and it is the only thing
in cocolog that runs `SERIALIZABLE`. At `READ COMMITTED` two workers arriving
together both see `suspended`, both take it, and both advance the same state from
the same point; the answers come out twice. ZiguratIP's `SERIALIZABLE` excludes
only other `SERIALIZABLE` transactions, so twelve claims queue for microseconds
each while the work that matters — loading a machine, proving, saving it — goes
on at `READ COMMITTED` all at once. A short critical section at the strongest
level and everything else at the weakest that is still correct.

The rest is in [STATUS.md](STATUS.md): why an empty claim means two different
things, why "the machine is gone" is not proof the first time you see it, and
what had to be fixed in ZiguratIP before any of this held.

## The same twelve, embedded

The knowledge base is a seam, and `embed/` is a third thing plugged into it:
the same eighteen `cocolog::*` procedures the server offers, implemented
in-process over the **Cicili MVCCS engine** (`ZiguratIP/MVCCS-cicili/`) and
the very `.cicili` table definitions the Parsi compiler generated beside its
C++ pair. It is in the one `cocolog` binary: `--embed [DIR]` (which
opens `./KB` when the directory is
left off) opens the store inside the process — no server, no
socket — and every command works unchanged, because the C client dispatches
each verb to the embedded engine behind the same `zg_conn` handle. The hooks
are weak symbols the interpreter carries either way; linking the engine in is
all that plugs it in.

An embedded store belongs to one process, so the group test's concurrency
moves inside it: `cocolog swarm A1 M1 A2 M2 ...` runs each worker as a thread
with its own session (the engine keeps transactions thread-local, and the
`SERIALIZABLE` claim is the same gate of one the server uses), and
`test/groups-embed.pl` runs the identical twelve-worker choreography and
checks. What the two arrangements measure, three runs each, same machine:

|                          | run 1 | run 2 | run 3 | run 4 | run 5 |
|--------------------------|-------|-------|-------|-------|-------|
| wire, fresh server       | 11.5s | 19.0s | 24.8s | —     | —     |
| embedded, fresh store    | 14.7s | 14.5s | 14.5s | —     | —     |
| wire, vacuuming in setup | 15.2s | 15.7s | 16.0s | 16.7s | 15.0s |

All green throughout. The first two rows are the measurement that forced the
vacuum's hand: the embedded times were flat because the store was new each
run, while the wire times grew because the server's store kept the dead rows
of every earlier run. The third row is the same wire test after `cocolog
vacuum` went into its setup — flat for as long as it is run, on the same
worked store the first row was ageing.

Then the same benchmark was pointed at a PERSISTENT embedded store
(`GROUPS_EMBED_STORE=DIR test/groups-embed.pl`), and what it found was not a
number but three storage engine bugs, shared by the C++ engine and the
Cicili port alike: a record sized at an exact chunk multiple measured one
chunk short everywhere it was read back (so its frees leaked and its holes
fit nothing), a fully-emptied page could never return to the allocator (the
whole-page test counted chunks a page can never surrender), and every
commit paid three syncs of two files even when it had written nothing —
which, for a choreography whose workers poll, was most of the wall clock.
All three are fixed in ZiguratIP, in `MVCCS/memory.cpp` and
`MVCCS-cicili/mvccs-lib.cicili` both, and the table after the fixes reads:

|                              | run 1 | run 2 | run 3 | run 4 | run 5 |
|------------------------------|-------|-------|-------|-------|-------|
| wire, vacuuming in setup     | 7.7s  | 7.9s  | 7.9s  | 7.9s  | 7.9s  |
| embedded, fresh store        | 8.7s  | —     | —     | —     | —     |
| embedded, persistent + vacuum| 9.7s  | 16.2s | 26.0s | 44.4s | 55.9s |

The wire halved and went perfectly flat — the server had been fsyncing
twice per client poll. The embedded fresh run dropped the same way. The
last row was, for a while, the honest open item: a persistent embedded
store stayed bounded but each run started slower than the last, walk-length
under the engine's one stream guard growing with the store's history. That
ager was then hunted through four more engine layers — the cursor read the
hexmap a byte at a time through a stream whose buffer every seek discarded;
`load_control` did nine reads where one block read serves; index storage
was swept when it should be **rebuilt** at truncate (four indexes held 72
of a vacuumed store's 168 pages, remembering every id they had ever seen);
and truncate reclaimed only settled DELETEs, never the superseded versions
an UPDATE leaves, so a machine claimed and released a thousand times left a
thousand old versions no vacuum would touch. With all of it fixed (the
ZiguratIP branch's "walk-length ager, solved" commit is the account):

|                              | run 1 | run 3 | run 5 | run 8 | run 10 |
|------------------------------|-------|-------|-------|-------|--------|
| embedded, persistent + vacuum| 5.1s  | 4.5s  | 4.8s  | 4.6s  | 4.6s   |

**Dead flat, and the store byte-identical at 912KB from run 1 to run 10.**
The persistent embedded arrangement is now the fastest way to run the
choreography — faster than the wire, faster than a fresh store every run —
because the vacuum in its setup now actually returns the store to the same
state every time. Nothing behind the engine's stream guard accumulates any
more: the guard protects work proportional to live data, not to history.
(When this was measured the guard was one mutex and serialised every
reader. It has since become a read-write lock whose shared side readers take
by default, which took the twelve-worker run from 5.3 s to 1.6 s on more than
one core — STATUS.md, "The one-core ceiling is lifted, and parallel reads are
the default". A write still takes the guard alone.)
And a worker killed mid-write no longer bricks the store: the recovery
walk salvages a torn tail — what a kill catches in flight never reached
its commit sync, so by shadow paging's own rule it never happened — keeps
every parseable record, and refrees the rest. Since 4.0.2 that holds of a kill
between any two of its writes: the next process finds the knowledge base as it
was before the commit or as it is after it, every index with it, and nothing in
between. `test/store-kill.pl` ends a cocolog at chosen writes to hold it to that.

## One query, several workers at once

The twelve above share machines by taking turns. Since 3.79.0 one query's
search can also be split, so several workers run parts of it at the same
time:

```console
$ cat squares.pl
spin(0) :- !.
spin(K) :- K1 is K - 1, spin(K1).
squares(X-Y) :- between(1, 12, X), spin(3000000), Y is X * X.

$ cocolog --kb demo consult squares.pl
consulted 3 clause(s) into 'demo'
$ cocolog --kb demo start sq "squares(P)"
started 'sq'
$ for w in p1 p2 p3; do
>   cocolog --kb demo --split --steps 1500000 --answers 0 work $w > $w.log &
> done; wait
$ cocolog --kb demo answers sq
  1. squares(1-1)
  2. squares(2-4)
  ...
  12. squares(12-144)
sq: 12 answer(s), finished
$ grep -h 'split;' p?.log
sq: split; 'sq#344' takes the first 5 of a choice point's alternatives, 'sq#345' the other 6
sq#345: split; 'sq#346' takes the first 2 of a choice point's alternatives, 'sq#347' the other 3
sq#344: split; 'sq#348' takes the first 1 of a choice point's alternatives, 'sq#349' the other 1
```

Each worker keeps the machine it runs. One with nothing to do says so in a
table of the store, and a busy worker whose machine has run two full turns
since its last split gives it a piece at the end of a turn: the oldest choice
point no pending cut, catch or cleanup can reach. Here that is between/3's,
whose remaining alternatives go to two pieces, half each, as those of member/2,
nth0/3 and a table of facts do. The pieces are copies, each with its own heap and trail, and between them they cover the
search once.

**Every answer is a row of the turn that found it**, written in that turn's
transaction. `cocolog answers` reads them from the store and sorts them into
Prolog's order: each piece knows where its part of the search stands in the
tree. So the answers come out once each and in order, whichever worker found
them and whenever, and a worker killed at any moment loses none: its turn
was rolled back, or its answers were committed with it. Read in order, the
first error, or halt, ends the query, as it would end a sequential run, and
what stands past it is not looked for.

On this box, three workers ran that query 2.0 to 2.4 times as fast as three
taking turns on it; STATUS.md has the runs.

**`library(distribute)` places the work** (3.80.0): the same round from a
program, every verb one `cocolog` command.

```prolog
:- use_module(library(distribute)).

?- dist_findall(X-Y, squares(X-Y), L, [kb(demo), workers(3), steps(1500000)]).
L = [1-1, 2-4, 3-9, 4-16, 5-25, 6-36, 7-49, 8-64, 9-81, 10-100, 11-121, 12-144].
```

It starts the query in a SNAPSHOT of the knowledge base -- `cocolog copy`,
every clause and declaration copied in one transaction read at SNAPSHOT
isolation, so a write another process commits meanwhile is not in it -- and
every piece of the query, being a machine of the copy, reads that one
snapshot. It raises the pool: a process a worker against a server, or one
`swarm W1 - W2 - ...` process over an embedded store, a thread a worker. It
waits, reads the answers back as terms in Prolog's order, raises the first
error as `query_error(Name, Message)`, and drops the query, its pieces, its
answers and its snapshot. Lesson
[58](tutorials/library/58-distribute.pl) runs it over an embedded store.

What it promises is what the store does: an answer is a row of the
transaction that found it, so the committed effects are exactly once even
where a turn runs twice -- a worker killed, its turn rolled back and run
again. What a goal does outside the store, a file or a socket, happens once
per run; keep it idempotent, or out of a distributed goal. What the pieces
still cannot do apart is in NOTDONE.md: their side effects are not put in
Prolog's order, a choice point a pending cut could reach is not split at
all, and the snapshot is a copy -- pinning the version a query began at
without one needs a transaction ZiguratIP can begin in the past.

**`library(replicate)` keeps the work in a second store** (3.81.0). The
store is where a query's work is -- its machines between turns and the
answers its turns found -- so a store lost is work lost. `cocolog dump
FILE` writes a knowledge base whole as it stood at one moment, in one
transaction read at SNAPSHOT: its clauses and declarations, every machine
chunk for chunk, every answer row, every tensor piece bit for bit.
`cocolog restore FILE` makes a knowledge base that state, in one
transaction. The file is canonical -- each section in one order, no row
id, no knowledge base's name, no worker's claim -- so two stores that hold
one state write the same bytes, and its last line counts the records and
hashes every byte before it, so a file cut short or changed is refused
before anything is written.

```prolog
:- use_module(library(replicate)).

?- rep_sync([kb(demo)], [embed('/var/replica'), kb(demo)], [], Counts).
Counts = [predicates(4), clauses(9), declarations(1), machines(3),
          chunks(33), answer_rows(5), tensor_pieces(0), outbox_rows(0),
          carried(whole)].

?- rep_follow([kb(demo)], [embed('/var/replica'), kb(demo)], [every(1)]).
```

A replica is a state the primary had, never a mixture: the dump reads one
snapshot, so a turn committed while it ran is all in it or none of it, and
the restore is one transaction, so a follower killed in the middle leaves
the replica as the sync before left it. When the primary is lost, a pool
raised against the replica takes each machine up where the last sync found
it; a turn the primary ran after that sync is run again, and its answers
are written once, by the replica's run. In the suite a server's query, its
pool of three and its follower killed together with `kill -9`, its
knowledge base then forgotten, finishes on the embedded replica with every
answer once and in Prolog's order. Lesson
[59](tutorials/library/59-replicate.pl) does it with two embedded stores.

It is asynchronous: what the primary committed after the last sync, a
program's own writes among it, is lost with the primary (answers are found
again; writes are not). Since 3.82.0 a follow's round carries only what
changed: `cocolog delta OLD NEW OUT` writes the units two dumps differ on --
a predicate, a machine, a query's answers, a tensor, an outbox row -- each
whole, and `restore` takes a delta only over the state it was made against
(exit 3, nothing written, over any other) and checks that it made the state
the delta promised. rep_sync/4 keeps the last dump it carried and says
`carried(delta(Written, Removed))`. Nothing decides that the primary is gone
or points the workers elsewhere (NOTDONE.md).

**An embedded store keeps a standby** (3.82.0). For a commit that returns
only once a second store holds it, a standby holds the store for its
primary, and the primary ships every commit there before it makes it:

```sh
cocolog --embed /var/standby standby 7400 &             # 127.0.0.1:7400
cocolog --embed /var/primary replicate 127.0.0.1:7400   # every commit, first
cocolog --embed /var/primary --split swarm w1 - w2 - w3 -
```

A primary killed mid-work has lost no commit it reported: the standby holds
each one first, and may hold one the primary never made (killed between the
two), never one less; the primary's next commit, finding the two apart,
sends its store whole. The replication is strict -- a primary whose standby
does not answer commits nothing -- so `cocolog --embed /var/standby
promote`, which makes the standby a store of its own under a new name,
fences the old primary until it stands by for the new one (`replicate off`,
then `standby`). In the suite a primary counting a commit a line is killed
`-9` mid-run and its standby holds the last line it said; a pool of three
threads finishes a query through a standby that then dumps the same bytes.
A server's store is ZiguratIP's, whose commit path cocolog does not change:
a server is followed by library(replicate)'s sync.

**Off the loopback, give both ends a secret** (4.7.0). Who can put rows into a
store can put clauses there, and a promoted store runs them:

```sh
umask 077; openssl rand -hex 32 > /etc/cocolog.secret     # the same file on both hosts
cocolog --embed /var/standby --secret /etc/cocolog.secret standby 0.0.0.0:7400 &
cocolog --embed /var/primary --secret /etc/cocolog.secret replicate db2:7400
```

The wire is TLS 1.3 then, keyed by the file, with no certificate: a stranger, a
false standby and one with another secret get nothing, and nobody reads what goes
by. The file is 32 bytes at least and its owner's alone (`chmod 600`). Each store
keeps the file's name, never what is in it, so the programs that open the primary
say nothing of it; where the file cannot be read nothing is committed, and nothing
goes in the clear. `--secret none` takes it away.

**Several standbys** (4.7.0): `replicate db2:7400,db3:7400`. Every one holds a
commit before it is made, so any of them can be promoted, and a promotion of any
stops the old primary. One that does not answer stops the commits, and is named;
the operator goes on without it by `replicate db3:7400`. After a promotion the others
are pointed at the new primary by `promote` and `standby`.

**An outbox for what a turn does to the world** (3.82.0). A turn may run
twice -- its worker killed before its commit, it is run again -- and a turn
rolled back never happened, so a mail it sent itself would go twice, or go
for a turn that never was. `outbox_put(Topic, Body)` writes a ROW that asks
for the mail, in the turn's own transaction: it commits with the turn, once
a key. A dispatcher, a process of its own, delivers the rows the store
holds:

```prolog
:- use_module(library(outbox)).
main :- outbox_deliver(clerk, send, Report), print(Report), nl.
send(Key, mail, invoice(N, To)) :- mail_server_send(Key, N, To).
```

Each row is claimed in a transaction of its own, handed to the goal and
marked done; a delivery that fails is given back, and a dispatcher that dies
between the effect and the mark leaves the row to the next, which makes the
effect again. Delivery is at least once, and every row has a key its
receiver can know a second delivery by. Lesson
[60](tutorials/library/60-outbox.pl) kills a dispatcher between a mail and
its mark.

**A dead worker's machine is taken at once** (3.82.0). A pool worker's note
on a machine names its process (`by:W@TIME inc=HOST:BOOT:PID:START`), so a
worker that finds the note of one that is gone takes the machine at once --
through 3.81.0 it waited out the minute a note took to go stale -- and busy
workers no longer split their machines for a dead worker's hungry row.
`cocolog reap` clears what dead workers left: their hungry rows, and their
notes made `reaped from W`.

## Prolog that trains

**Coco is a Prolog that trains.** Most languages bolt machine learning
on through a foreign library; Coco makes it part of the logic. A
network is a term you assert, training is a goal you call, and the
learned weights are facts — saved, queried, and reloaded through the
same knowledge base that holds your rules. The last seam to be filled:
[modules/torch/](modules/torch/README.md) puts libtorch behind the module system, so a
Prolog program can load a dataset the Files module vouched for, train a
network on it, and `params_save` the result — an assert of the
parameters *as terms*, which the knowledge base persists like any other
fact.
It is a LOADABLE module — `library/torch.so`, built by
`sh modules/torch/build.sh` and reached with
`use_module(library(torch))` — because a dependency this large should
not be everybody's: a cocolog with no libtorch still builds and still
runs, and `ldd` on the binary shows no torch at all. `test/torch.pl`
runs the whole story: train, store in Zigurat, reload in a fresh
process, predict identically.

The classic AI/ML challenges pass, one `.pl` file at a time.
**[tutorials/tensor/](tutorials/tensor/README.md) holds forty-two such programs**,
each a documented file carrying `train`, `test` and `predict` as
separate goals in separate processes — the store carries the model
between them: regression and classification, two-moons and spirals,
autoencoders and denoising, CNNs through a mini-LeNet, batch norm,
dropout, learning-rate schedules, LSTM sequence models with embeddings,
fitted Q-iteration reinforcement learning -- and, in 42, object detection
on real photographs, the Penn-Fudan pedestrians, trained on a T4 with the
boxes-to-cells assignment, the suppression and the matching written as
clauses, its results drawn in [tutorials/tensor/](tutorials/tensor/README.md). They are the fourth
tutorial category — `cocolog -s test/tutorials.pl` runs all 131 files,
the hundred and twenty-six torch processes included, green and deterministically
in about eleven minutes on this Mac before tutorials 32 to 41 joined -- up
from forty-five seconds before the transformer lessons did -- and those ten
add about three and a half minutes between them, measured one by one. The
one to read first is
[22-embedding-lstm](tutorials/tensor/22-embedding-lstm.pl), the shape of every
text classifier at toy scale — token ids through a learned embedding
into an LSTM, trained to remember whether token 3 ever appeared:

```console
$ ./cocolog --embed /tmp/tut run tutorials/tensor/22-embedding-lstm.pl train
trained: final nll 0.0117
saved
$ ./cocolog --embed /tmp/tut run tutorials/tensor/22-embedding-lstm.pl predict
[0,1,2,3,4,5]  ->  contains token 3
[0,1,2,4,5,6]  ->  no token 3
[3,0,0,0,0,0]  ->  contains token 3
[7,7,7,7,7,7]  ->  no token 3
```

That third line is the point: the token sat at the very start and the
LSTM carried the fact across five further steps, in a model that was
trained by one process, stored as terms, and is answering in another.
And [24-q-learning](tutorials/tensor/24-q-learning.pl) ends the classics
with reinforcement learning — fitted Q-iteration on a gridworld, the
DQN idea built from nothing but a defined function for the Q-network,
`list(q(Ps, Xall))` for the Bellman targets and `mse(q(Ps, Xs), Y)`
under Adam for the regression, whose greedy policy walks the optimal six
moves around the pit.

Underneath: a full torch surface — layers, losses, optimisers, metrics,
and device selection with honest CUDA refusal rather than silent
fallback — models persisted as Prolog terms via
`model_save`/`model_load`, and an MVCC storage engine (ZiguratIP) so
learned knowledge survives the process the same way asserted knowledge
does. Where a neural net stops — explaining, constraining, chaining
conclusions — the Prolog engine picks up, because they were never in
different systems to begin with.

### Two execution paths, one set of predicates

A tensor predicate names a value. *When* the arithmetic behind it
happens is module state, not something the clause says, and there are
two answers. `tensor_execution(torch, eager)`, the default, computes at the
predicate that names the tensor, as the module always did.
`tensor_execution(torch, graph)` records a node there instead and computes at
the first predicate that needs the numbers -- `tensor_to_list`,
`tensor_item`, `tensor_reduce`, `tensor_grad`, or the model predicate
that reads the tensor. A program written for one path runs unchanged
under the other: the same predicates, the same arguments, the same
answers -- and on a CPU IDENTICAL answers rather than close ones,
because the graph path forces through the very workers eager calls, and
a random leaf draws at record time, in program order. What a recorded
node knows before anything runs is the gain: its shape, from libtorch's
meta device, so `tensor_shape/2` costs nothing and a shape error is
refused at the goal eager refuses it at; a node built on a branch that
fails is never executed; and on a CUDA device forced values stay on the
device, consumers copy back, and a forward that recurs with the same
shapes is captured the second time as one CUDA graph and replayed after
that. A closure holding a parameter is never captured, since a replay
builds no tape. Autograd came with the path: `tensor_parameter/2`,
`tensor_agg/3`, `tensor_grad/3` and `tensor_step/4` let a training loop
be written as clauses and differentiated by libtorch's own tape, and
nothing is ever mutated -- a step is a NEW parameter the program threads
on, the way a Prolog program threads anything.
[modules/torch/DESIGN-lazy-graph.md](modules/torch/DESIGN-lazy-graph.md)
is the contract and the measurements;
[29-sgd-by-hand](tutorials/tensor/29-sgd-by-hand.pl) is the loop in
Prolog; [30-two-paths](tutorials/tensor/30-two-paths.pl) is the claim as
a program.

Three gates hold it inside `make test`: `torch-graph` compares every
producer, an eleven-op expression, a failing branch, a freed input, two
draws forced in reverse order, and six tutorials under both paths for
EQUALITY; `torch-grad` holds the gradients to the analytic least-squares
values within 1e-6, to `2W` for `sum(W.W)` exactly, and equal across the
paths; `torch-replay` SKIPs without a CUDA device and is GREEN on the
Colab T4, where every producer sits within 1e-4 of the CPU, a forward
forced six times executes its four nodes once and replays five times,
and a closure with a parameter replays zero times.

**Tutorial 30 is the demonstration.** Nothing in its clauses mentions
the mode: `train` fits a plane by a hundred SGD steps from the same
seeded random start, once under each path in one process, prints both,
and refuses to save unless they are identical to the digit. Run on this
Mac and on a Colab VM with a Tesla T4, from outside the file with the
path and the device as a goal prefix, the fit is the same in all six
places -- the plane is w = [2, -3], b = 0.5:

| machine | device | path | loss | w | b | recorded / executed / replayed / pending | wall, process start included |
|---|---|---|---|---|---|---|---|
| Mac, i9-9880H | cpu | eager | 2.01e-8 | [2.0002079, -2.9998102] | 0.4999986 | 0 / 0 / 0 / 0 | 0.60 s |
| Mac, i9-9880H | cpu | graph | 2.01e-8 | [2.0002079, -2.9998102] | 0.4999986 | 501 / 501 / 0 / 0 | 0.59 s |
| Colab VM | cpu | eager | 2.01e-8 | [2.0002079, -2.9998102] | 0.4999986 | 0 / 0 / 0 / 0 | 0.81 s |
| Colab VM | cpu | graph | 2.01e-8 | [2.0002079, -2.9998102] | 0.4999986 | 501 / 501 / 0 / 0 | 0.78 s |
| Colab VM | T4, cuda(0) | eager | 2.01e-8 | [2.0002079, -2.9998102] | 0.4999986 | 0 / 0 / 0 / 0 | 0.77 s |
| Colab VM | T4, cuda(0) | graph | 2.01e-8 | [2.0002079, -2.9998102] | 0.4999986 | 501 / 501 / 0 / 0 | 1.23 s |

(Every row's full weights are `2.00020790100098, -2.99981021881104` and
its bias `0.49999862909317`. Eager records nothing, so its stats are
zero; under graph the hundred steps record 501 nodes and every one is
executed by the `tensor_item` and `tensor_grad` that read it, so nothing
is pending when the goal ends. Measured 2026-09-02.)

The file's three goals, each its own process against the store, agree
the same way on both machines:

| goal | what it checks | Mac | Colab VM |
|---|---|---|---|
| `train` | eager and graph fitted in one process; `halt(1)` unless identical | identical, saved | identical, saved |
| `test` | the model reloaded under the graph path; rmse on 32 fresh rows under 0.01 | rmse 0.000133, ok | rmse 0.000133, ok |
| `predict` | both paths predict two rows; a [3,4] by [4,5] matmul knows its shape [3,5] with 0 executed and 3 pending; a [3,4] by [5,6] matmul is refused at the goal with nothing run; after one read, 3 executed and the [5,6] leaf still pending | as stated | as stated |

The predictions were `1.72068` and `-0.30111` against the plane's
`1.72077` and `-0.30084`, under both paths, on both machines.
Since that run, tutorial 30 has been made a GPU tutorial: every goal puts
the process on the CUDA device, and where there is none it says so and
stops, so the Mac rows above are its last CPU run and the Colab T4 is
where it lives now. Its CPU twin is the next file.

[31-tensor-expressions](tutorials/tensor/31-tensor-expressions.pl) is
the same program a second time, on six rows, in the syntax the
predicates were asking for. `matmul` is an infix operator at the
priority of `*`, every unary predicate is a prefix operator, and a DCG,
`expr//2`, turns an expression into the list of tensor goals it stands
for -- one per node, fresh variables for the results -- which `:=` runs
and then frees every result but the last:

```prolog
L := mean((X matmul W + B - Y) ^ 2.0)
%% the loss, as goals: [tensor_binary(matmul,1,3,_G1831), tensor_binary(add,_G1831,4,_G1713),
%%                      tensor_binary(sub,_G1713,2,_G1595), tensor_scalar(pow,_G1595,2.0,_G1471),
%%                      tensor_agg(mean,_G1471,_G231)]
```

The list is the same under both paths -- the grammar cannot tell which
is in force, which is why it is named for what it does and not for a
path -- and the fit is identical to the digit again, eager against
graph, on the six rows. The one rule to know: a float is a number and an
integer is a handle, because a handle IS an integer, so `X * 2.0`
doubles X and `X * 2` names handle 2. And what asks about a tensor rather
than making one stands outermost on the same right-hand side and answers
a term: `V := item(mean(E))`, `L := list(E)`, `S := shape(E)`,
`Gs := grad(L, Ps)`, `Tr-Te := split(E, N)`, `S := stats` -- so a file
written in expressions calls no tensor predicate but `tensor_free`, and
the tutorials from 31 on do not. A program defines a function of its own
as a clause, `loss(X, Y, W, B) ::= mean((X matmul W + B - Y) ^ 2.0)`, and
uses it by name in any expression; or it adds a clause to `expr//2`
itself, in the grammar's own syntax. And a PROCEDURE is a DCG rule whose
body is bindings, `V = E`, each run through `:=`, and whose output list is
every tensor it made -- `exec(step(X, Y, W, B, LR, W2, B2, Loss))` runs
it and frees all of that but what the head returns. The reader translates
`-->` as it translates any grammar, so nothing is declared for it, and a
procedure called inside another threads its temporaries up to the caller;
from tutorial 31 on, every forward pass, cell, loss and data generator is
one, and so are `train`, `test` and `predict` themselves, with the
module's predicates -- `torch_seed`, `model_load`, `params_save` and the
rest -- as nonterminals inside them; what stays a predicate, in braces, is
the loop that steps an optimiser, since `adam_step` frees the old
parameters itself and a rule must not emit what something else frees.

**And a second backend under the same predicates.** The switch is
`tensor_execution(Backend, Mode)`, `torch` or `tensorflow`, `eager` or
`graph`: [`library(tensorflow)`](modules/tensorflow/README.md)
is TensorFlow's C library wrapped once behind the same `tensor_*` names,
registered with the torch module at load and handed every call while it is
selected. Under either mode a read or a gradient compiles the closure it
needs, once, into a TensorFlow function the eager runtime calls on the
device, with `TF_AddGradients` inside it -- so the eager path differentiates
too, though TensorFlow's eager C API has no tape of its own, and a
parameter never crosses to the host. The grammar emits the predicates, so an
expression, a procedure and a tutorial written in them run on either
library from one file, the backend chosen from outside --
`tensor_execution(tensorflow, graph), train` -- and `seed/1` seeds
whichever is selected. The third argument is the device,
`tensor_execution(Backend, Mode, cpu | cuda | auto)`, on either library and
under either mode: `auto` takes cuda when there is one, and `cuda` where
there is none runs on the CPU and says so on stderr, so a file that names
cuda runs everywhere and the notice tells the reader why it is slow.

**Where a model trains, and where it runs** -- three questions the owner
asked, answered by runs:

1. *Trained under `graph` on a GPU, predicting under `eager` on a CPU?*
   Yes. `params_save` writes each parameter as its shape and its numbers
   into the knowledge base, and `params(Name)` rebuilds them on whatever
   backend, device and mode are current when it loads, so a store belongs
   to no library and no device. The device is the switch's third argument,
   `tensor_execution(Backend, Mode, cpu | cuda | auto)`, on either library
   and independent of the mode: `auto` takes cuda when there is one, and
   `cuda` on a machine without one runs on the CPU and says so.
2. *Is `eager` the way to hand work to the GPU and keep the CPU free?* No:
   `eager` and `graph` are about WHEN, not WHERE, and either mode runs on
   either device. Eager computes each goal as it runs, so a value or a
   shape is readable at any point and an error surfaces at its goal --
   preprocessing, prediction, debugging. Graph records and makes one
   compiled call a step, so the CPU does the least driving. Handing work to
   the GPU is the third argument, and graph relieves the CPU more than eager
   does, one call standing for hundreds of launches.
3. *Trained on TensorFlow, tested on torch, and the reverse?* Yes, both
   ways, and run: tutorial 31 trained under `(tensorflow, graph)`, then
   tested under `(torch, graph)` and predicted under `(torch, eager)` from
   the same store, rmse 0.0018, and trained on torch, tested and predicted
   on TensorFlow, rmse 0.0011; 32's ResNet trained on either and tested on
   the other, accuracy 1.00 both ways.
   Two caveats: only the `tensor_*` programs, 29 onward, are portable --
   1 to 28 use libtorch's `model_*` modules, which have no TensorFlow side;
   and the two libraries agree within float tolerance, not bit for bit, and
   draw different random numbers from one seed, so weights trained on each
   differ.
4. *Is the difference between `eager` and `graph` only the gradient?* No:
   both differentiate, on both libraries. The difference is WHEN work
   runs. Eager executes each producer as its goal runs, so every handle has
   a value at once; graph records, and nothing runs until a read, when the
   whole closure -- a training step's loss, gradients and new parameters --
   is compiled once per structure and thereafter runs as ONE call (torch:
   a lazy graph with CUDA-graph replay; TensorFlow: one function). What
   follows from that: on a GPU graph is the faster path, since one call
   stands for hundreds of launches and the CPU drives less; under graph
   the intermediates a program never names are never kept, so it holds
   less; a runtime error surfaces at the read rather than at the goal
   (shape errors are refused at the goal under both, by rule); and under
   TensorFlow eager a gradient recomputes its forward pass inside the
   gradient's call, a cost graph does not pay. `tensor_graph_stats/1`
   shows the two: recorded and replayed count under graph, executed
   under eager.

**And every network in the tutorials written in it.** Tutorials 1 to
30, the classics from linear regression to a character transformer,
were rewritten from the module's `model_*` layers into expressions, one
program each on both libraries; and 32 to 41 are ten more, each the
architecture in the open rather than a layer of the module: a ResNet
and a U-Net, whose convolutions are nine shifted matmuls in a
pixels-as-rows layout; a transformer encoder and a GPT-style decoder,
where a batch of sequences attends as ONE masked score matrix; a VAE, a
GAN and a diffusion model; a graph convolutional network on the karate
club; a RealNVP flow that can state a density; and an encoder-decoder
with additive attention that prints its weights. Every one trains on
this Mac's CPU in seconds to a minute, has a `test` goal with a number
it must reach, and prints the same results under both paths -- checked
for all ten. What they share is [library(tensor_expr)](library/tensor_expr.pl):
the grammar, the composites -- softmax, layer norm, GELU, the
convolution, the losses -- Adam and SGD as steps that answer new
parameters, and the store as the place a parameter list goes between
processes.

The same ten on the Colab T4, under `torch_device(cuda),
tensor_execution(torch, graph)`, reached the same test numbers -- the flow's NLL
0.6454 for the Mac's 0.6491 was the largest difference, a GPU's
arithmetic against a CPU's -- and took this long for `train` and `test`
together, beside the Mac's three goals:

| tutorial | Mac CPU, three goals | Colab T4, graph path, train and test |
|---|---|---|
| 32 ResNet | 4 s | 5 s |
| 33 U-Net | 6 s | 6 s |
| 34 transformer encoder | 15 s | 19 s |
| 35 GPT | 24 s | 23 s |
| 36 VAE | 7 s | 10 s |
| 37 GAN | 59 s | 93 s |
| 38 GCN | 5 s | 4 s |
| 39 RealNVP | 27 s | 35 s |
| 40 DDPM | 40 s | 43 s |
| 41 seq2seq with attention | 18 s | 27 s |

Nothing here is big enough for the device to matter: every tensor is a
few kilobytes, each step is dozens of launches, and the Prolog that
composes them runs on the VM's two CPUs. The line where the T4 earns its
keep is tutorial 29's heavy goal, above. Tutorial 30 on the same T4 was
the one instructive failure: its fits printed the same fourteen digits
under both paths and its identity check still failed, because eager's
handles never leave the CPU while the graph path computes on the
device, and the loss's reduction differed by 6.5e-12. The check is a
tolerance now, and the run says which device did what.

**And what the table does not say, said plainly.** The T4's graph row
is the slowest of the six, because a sixty-four-row fit is far too small
for a GPU: each step moves its leaves to the device and copies the loss
and two gradients back, and a closure with parameters never replays.
Every tutorial composes its tensor work in Prolog now, so the path
applies to all of them; the ones written against `model_train` before
were neither faster nor different under it, their loops living inside
libtorch's C++ and recording nothing. Where
the device earns its keep is tutorial 29's `heavy/3`, the same loop on
200000 rows by 64 features for 200 steps: the VM's two CPUs 3.8 s eager
and 4.3 s graph, the T4 1.5 s with its start-up, the same loss and the
same distance from the plane to six decimals on all three -- and at
20000 by 32 the T4 was the slower one, 1.4 s to 0.8 s. The arithmetic
has to be worth the device's while, and the numbers say where that
line is.

And because a trained model is clauses, it travels the way clauses do.
[colab/COLAB.md](colab/COLAB.md) is that claim on free hardware: one
Colab session trains on its GPU into a knowledge base that Google Drive
keeps between sessions, a Cloudflare tunnel publishes Zeytun's
read-only view of it, and every other cocolog — another Colab, a
laptop's `?- ` prompt — does `Ps = params(t07_xor)` and the network's
expression over `--http`, the weights arriving as terms and the
prediction running wherever the querier is. One writer, many readers, enforced by which
port is public; `test/tunnel.pl` rehearses the edge locally, port for
port and Host for Host.

## Coworking: Cocos that work a problem together

**Coco is built for coworking** — several cocolog instances sharing one
job through knowledge bases, with no coordinator process, no message
queue and no protocol invented for the occasion. Everything that moves
between coworkers is clauses in a store: a worker announces itself by
asserting, waits for a peer by *asking the peer's knowledge base*,
fetches data by reading rows, and hands its result over by saving a
model — because **a trained model is clauses**, a coworker's finished
work is queryable the moment its turn commits, by anyone, with plain
Prolog.

[coworker/](coworker/) holds two worked arrangements over the same
split dataset, each self-contained and runnable with one `sh run.sh`:

* **[accumulator](coworker/accumulator/)** — fan-in. Three trainers in
  parallel, each on its own third of the data into its own knowledge
  base; a fourth instance polls each part for the model **by its
  name** — `torch_model(rings, _)`, an answer that flips exactly when a
  publish turn commits — then averages the three parameter sets
  (one-shot federated averaging, in Prolog, over the flat float lists),
  saves the accumulated model, tests it on held-out data and predicts.
* **[balancer](coworker/balancer/)** — all-gather, no centre. Every
  worker owns a third, waits for its peers, fetches the two thirds it
  lacks out of their knowledge bases, trains the full model itself and
  publishes it back — so **any of the three answers**, and queries go
  to whichever node is up or nearest.

Each part's connection is an environment variable, so the same scripts
run against three separate servers on three machines. The suspended
machines of the [twelve-interpreter demos](#twelve-interpreters-four-states)
are the same idea one level deeper: there the coworkers share not just
the knowledge but the *proof in progress*.

## The tracer speaks SWI

`--trace` turns on a four-port tracer: `Call`, `Exit`, `Redo` and `Fail`
lines in SWI-Prolog's own format, on stderr, for every goal the engine
proves — and `trace/0` / `notrace/0` switch it from inside a program, as
they do there. It is held to SWI the way everything here is held to
something: `test/trace.pl` asks both tracers the same queries over the
same program and compares the port lines one for one, down to the
subtleties — a `Redo` re-entering a clause shows the call with its
bindings undone, taking the other arm of a `;` (or the else of an
`->`, or failing out of a `\+`) is a `Redo` of the call it sits in,
a deeper `Redo` reopens the calls it is nested in so their `Fail`
prints when the failure finally crosses them, and a call whose
remaining clause heads can never match is discarded in silence, which
is the quiet SWI's clause indexing buys. The engine's design pays for
itself here: the continuation is a term, so the `Exit` port is just a
marker the body proves its way through, and a frozen machine carries
its pending exits with it. The tracer also RECORDS instead of printing,
for a window of a run that reached it untraced at full speed
(`'$trace_window'/4`), and a run can be JOURNALLED: every call that
reaches the world -- the clock, the environment, a file, a stream, a
process, a thread -- written down with its answer, so that a replay is
answered from the journal, does none of it again, and stops where it
leaves the run it replays. And an error nothing caught is followed, after
its message, by WHERE IT WAS RAISED: the goal that raised it and the
goals each engine still had to run -- or, with `--backtrace` (the tracer
running and printing nothing), every call it was made in, as SWI writes
them with library(prolog_stack):

```console
$ cocolog --backtrace -s t.pl
ERROR: -s main: //2: Arithmetic: evaluation error: `zero_divisor'
ERROR: In:
ERROR:   [5] _G66 is 2/(1-1)
ERROR:   [4] oops(2,1,_G66)
ERROR:   [3] step2(2,_G66)
ERROR:   [2] step1(3)
ERROR:   [1] main
```

`--no-backtrace` keeps the message alone. **[TRACING.md](TRACING.md)** is
the whole story: turning it on, reading the ports, the subtleties, how
the conformance is kept, where an error was raised, the window and the
journal. The window and the journal are what **[the flow
libraries](#the-flow-libraries-debugging-a-prolog-program-by-reading-it-not-stepping-it)**
stand on.

## The Emacs mode

[emacs/](emacs/README.md) holds **cocolog-mode**, a Prolog major mode
with two ideas of its own: a variable can be a *colour* instead of a
name — same colour, same variable, which is how Prolog scopes them
anyway — and a test case lives in a comment beside its rule, where
`C-c C-t` runs it and draws the whole execution graph underneath, every
clause tried, as comments that survive git and any other editor. The
mode carries its own Prolog engine in Emacs Lisp so all of that works
with nothing installed — and that engine is a deliberate shadow of this
interpreter, held to it twice over: offline, `make coco` in `emacs/`
asks both the same 234 queries and compares; live, every graph drawn on
a machine with a cocolog binary is certified against it on the spot,
with the four-port trace of the rule refreshing alongside. Pickers
insert the goals, the grammar pieces and the torch rules (`C-c C-i`,
`C-c C-g`), and `C-c C-e` [traces a goal](TRACING.md) under the real
interpreter in any of the four knowledge-base arrangements.

## Status

The interpreter, the serialisation, all four transports, the schema and
the concurrent arrangements are done and tested; `make test` ends
`red: 0` over **66 cases** — seven `.cicili` binaries and fifty-nine Prolog
scripts, three of them TLS and one of them a window under Xvfb. Read the
per-case lines rather than the last one, and count the SKIPs: a case that
needs a server, `swipl`, raylib, libtensorflow or a CUDA toolkit says so by
name instead of failing, and `red: 0` is printed over a run where nothing
happened just as happily as over a real one.
See [STATUS.md](STATUS.md) for what is finished, what it cost to get there, and
what is known to be missing.

**Where cocolog differs from SWI-Prolog and from ISO is one table:
[COMPAT.md](COMPAT.md)** — every row checked by running the same goal on both,
the ones that can give a silently different answer first (`retract/1`
takes a clause of a predicate nobody declared dynamic, `abolish/1` keeps the
predicate known;
since 2.0.0 integers stop at 64 bits with an error rather than wrapping, and
text is counted in characters), and for each what to write instead.

**The heap is collected since 1.8.36.** It used to be given back by
backtracking alone, so a deterministic recursion held everything it had ever
built: `count(2000000)`, three lines of Prolog, finished holding 560 MB of
heap, and a failure-driven `between/3` loop of the same length peaked near a
gigabyte. Both now peak between 43 and 55 MB; of fifteen timed pairs of the
old binary and the new, the new was faster in thirteen. The collector
slides what is reachable down in order between two steps of the engine, so
the choice points' marks stay true — `coco_heap_gc` in `lib/solve-gc.cicili`,
and STATUS.md, "The heap is collected", for the measurements and for what
it does not reach yet.

**How cocolog compares to Python and to SWI-Prolog** — across the
language aspects, the backend work, and the four separate senses of
"AI-friendly" — is written down once, honestly, in The Coco's
[bench/languages.md](https://github.com/saman-pasha/coco/blob/master/bench/languages.md).
It lives in a `bench/` directory because a comparison is a benchmark of
a different kind and obeys the same rule: no sentence claims a number
that has not been printed.

**It opens with the everyday row**, because that is where most language
choices are actually made: ease of entry, syntax weight, how a page
reads, how much code a thought costs. There the "less code" claim is a
measurement rather than an adjective — an entire proof-of-authority
consensus in **39** non-comment lines, outnumbered by its own
explanatory prose nearly three to one — and it is granted honestly that
Python wins ease of entry outright, that Prolog's steepness lives in
semantics rather than syntax (a better language to read RULES in, a
worse one to read EXECUTION in), and that misapplied Prolog is MORE
code than Python, not less.

It is honest in both directions throughout, which means cocolog loses
often — strings, GC (the heap collector arrived in 1.8.36, after that page
was written), tabling (which 5.1.0 brought), tooling, ecosystem — and the rows where it
genuinely differs compare positions rather than languages: a clause is a
row other processes read, a turn is a transaction, and a suspended proof
is data any process can finish.

**`clause indexing` used to be on that list of losses and is not any
more**, which is the benchmark's one unambiguous success: it named the
gap, the gap was closed, and the same script re-measured it.

### How fast it is, measured rather than asserted

Five small programs, the same task in each language, every lane's answer
checked against every other's before a number may print — `sh
bench/langs.sh`, with its runs from 1.8.48 on in
[bench/README.md](bench/README.md). `--local` is the in-memory
arrangement, `--embed` the MVCCS engine linked into the process, SWI-Prolog
runs the very same `.pl` files with `-O` and as installed, and
`cpython + sqlite3` is there because a dict is not a database and timing
one against a store measures the guarantees rather than the engine:

| task (one rep) | cocolog --local | cpython | swipl -O | swipl | cocolog --embed | cocolog server | cpython + sqlite3 |
|---|---|---|---|---|---|---|---|
| naive reverse, 400 elements | 0.004908 s (1.1x, 1.9x) | 0.004614 s | 0.002589 s | 0.002931 s | 0.005362 s | 0.005893 s | 0.005118 s (1.1x) |
| 8-queens, all 92 solutions | 0.005242 s (2.4x, 2.8x) | 0.002198 s | 0.001840 s | 0.032128 s | 0.004827 s | 0.004735 s | 0.001972 s (0.9x) |
| 100 000 additions, one at a time | 0.012041 s (2.8x, 2.7x) | 0.004284 s | 0.004407 s | 0.090732 s | 0.012529 s | 0.011861 s | 0.026686 s (6.2x) |
| 1000 keyed lookups over 200 facts | 0.000341 s (4.6x, 2.3x) | 0.000074 s | 0.000151 s | 0.002096 s | 0.000361 s | 0.000331 s | 0.011921 s (161.1x) |
| generate-and-sort 5000 integers | 0.003162 s (1.8x, 1.9x) | 0.001764 s | 0.001682 s | 0.015741 s | 0.003225 s | 0.003205 s | 0.002433 s (1.4x) |

(Run N: cocolog 1.8.48, macOS, i9-9880H, Python 3.11.13, SWI-Prolog
10.0.2; the two multiples are of CPython and of `swipl -O`. The sqlite
column pairs every task with a durable Python -- the data as committed
rows, read back through the database per rep. The Linux box of Run M reads
the same shape by its ratios; neither compares with the other in seconds.)

**So cocolog is 1.1-4.6x CPython and 1.9-2.8x SWI-Prolog as a language**,
and 5 to 7.5 times faster than `swipl` without its `-O` on four tasks of
five: SWI as installed builds every `is/2` expression as a term and calls a
predicate on it. The spread is the interesting part: list work and sorting
are cocolog's best showings (1.1x, 1.8x CPython), and the keyed lookup and
the counting loop its worst (4.6x, 2.8x) -- the lookup's 4.6x read against a
CPython lane whose fixed cost came out high, so likely less. Start-up is not
the reason: every arrangement boots in 0.11-0.18 s here, as Python and SWI
do.

**But cocolog is a state machine, not only a language, and as a state
machine it is measured against a language with a database: against
`python + sqlite3`, which keeps the same promises — rows that outlive the
process, the build committed as one transaction, an index on the key —
cocolog's store is 33 times faster at a thousand keyed probes and 2.1
times faster on the counting loop, where every addend is a row.** It is
level on naive reverse and 1.3-2.4 times slower where the work is
computation over data read once, because there the sqlite lane runs at
Python's own speed and cocolog's at its interpreter's:

| task (one rep) | cocolog --embed | cocolog server | cpython + sqlite3 | cocolog against it |
|---|---:|---:|---:|---|
| 1000 keyed lookups over 200 facts | 0.000361 s | 0.000331 s | 0.011921 s | **33x faster** (server 36x) |
| 100 000 additions, one at a time | 0.012529 s | 0.011861 s | 0.026686 s | **2.1x faster** (server 2.2x) |
| naive reverse, 400 elements | 0.005362 s | 0.005893 s | 0.005118 s | level (1.05x; server 1.15x slower) |
| generate-and-sort 5000 integers | 0.003225 s | 0.003205 s | 0.002433 s | 1.3x slower |
| 8-queens, all 92 solutions | 0.004827 s | 0.004735 s | 0.001972 s | 2.4x slower |

**Over a socket costs nothing the two-point method can see.** With a turn
committed against a store the harness empties per run, every task sits
within a few percent of the in-memory lane but naive reverse (20 %): the
pipelined client, the turn-wide write batch and the mapped store left the
wire's per-rep cost too small to measure. And the sqlite column splits by
where the work is: computation over durable rows costs Python 0.9-1.4x over
its own dict — the same near-nothing cocolog's store lanes pay over
`--local` — while per-row store traffic trades sides: the cursor's addends
cost sqlite 6.2x on the counting loop, and the thousand keyed probes cost
python + sqlite3 33x what they cost `--embed`.

**The benchmark found two defects on its way here**, both fixed long
before 1.8.48: a keyed lookup that walked every clause, so its gap to a
dict grew with the table where an index keeps it flat (the lookup-shape
table under each run in bench/README.md still checks it), and writes that
were quadratic in the clauses already there, until the write batch spanned
the turn. Neither fix touched the per-inference cost.

## A worked store slows down. Truncate it.

This is the one piece of operating knowledge cocolog demands, and skipping it
costs a factor of five.

**The knowledge base grows with use, not with data.** A deleted row is kept
under MVCC so that a transaction entitled to an earlier view can still read
it, and nothing reclaims those versions on its own. The workload does not look
like deleting, which is why this is easy to miss: saving a machine rewrites
its row, so a proof of thirty turns leaves twenty-nine dead ones; `forget`
then `consult` leaves a dead copy of every clause. The *live* contents stay
the same size. What grows is the number of dead versions every read walks
past — so nothing breaks, and everything gets slower.

Measured, twelve interpreters over four machines, identical work every time:

|  | wall clock |
|---|---|
| empty store | 12s |
| the same store, five runs later | 32s |
| a store a few hundred test runs old | 60s |
| that store, after one `TRUNCATE` pass | 16s, stable thereafter |

Five times the wall clock on identical work and identical live data. Every
benchmark number in this README was taken against a fresh store, and a number
taken against a worked one measures the store's history, not the change being
tested. **If an unexplained slowdown appears and the answer to "when was this
store last truncated" is "never", that is the cause** until proven otherwise.

`TRUNCATE` is ZiguratIP's vacuum — per table, reclaiming only rows committed
as deleted that no running transaction can still be entitled to, so it is
safe against a knowledge base in use (`ZiguratIP/doc/truncate.md` is the full
account). cocolog carries the pass in three forms, one per kind of caller:

```sh
cocolog vacuum                       # against the server (make schema ships
                                     # the cocolog::vacuum procedure it calls)
cocolog --embed DIR vacuum           # the same pass, embedded — the Cicili
                                     # engine's own truncate over the same
                                     # four tables
cocolog --vacuum query "vacuum_kb"   # from inside a program; also
                                     # vacuum_kb(Live) for the live count
```

The verb prints — and `vacuum_kb(Live)` answers — the number of **live** rows
left behind, which is the more useful number than the reclaimed count: run it
twice, and the second answer being the same is what says there was nothing
left to reclaim. It is store-wide, not per `--kb`, because a dead row no
longer has a knowledge base to belong to.

Run it the way any store with MVCC and no background vacuum wants its
maintenance run: **on a schedule, whenever the store has been worked** —
between benchmark runs always, between test-suite runs if the numbers are to
mean anything (`test/groups.pl` and `test/ruler.pl` run it in setup, which is
why they no longer slow down run over run), and periodically in any
long-lived deployment. The first measured pass took a 35MB store down to its
263 live rows.

Three caveats, so the schedule is chosen with open eyes:

* **It spends point-in-time reads.** The reclaimed versions are exactly what
  `SNAPSHOT` isolation and `rollback_transaction_to` read from, so after a
  pass the store cannot be read at a moment before it ran. Giving that up is
  an operator's decision, which is why `vacuum_kb` is **gated**: without
  `--vacuum` on the command line it raises
  `permission_error(vacuum, knowledge_base, _)` — a refusal, never a quiet
  no-op — and a program never spends the store's history unless the operator
  said this run may. The `vacuum` verb needs no flag; typing it is the
  decision.
* **A store written before the schema made every column `NOT NULL` can never
  be reclaimed** — `TRUNCATE` refuses rows carrying a NULL, and old stores
  have them (`machines.note`; STATUS.md has the story). For those the only
  cure is a fresh data directory.
* **A vacuumed store is fast, not small.** Reclaimed pages go back to the
  allocator for any table to reuse; the files do not shrink. What recovers is
  the number of dead versions every read walks past — which is the thing the
  measurements above show was being paid for.

cocolog is a client and modifies neither of the projects it uses — but running
twelve of it at once turned up four faults in ZiguratIP, from unguarded B-tree
walks over the shared page store to a documented Parsi clause that had never
compiled. Those are fixed in ZiguratIP itself; its `doc/concurrency.md` is the
account.

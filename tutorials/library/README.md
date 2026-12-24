# Library: one lesson per library that ships

*One of four tutorial categories — `../basics/` is the language, this
is what ships, `../opencv/` is image processing, `../tensor/` is the
deep end.*

    COCOLOG_LIBRARY=$PWD/library ./cocolog run tutorials/library/12-json.pl main

Set `COCOLOG_LIBRARY` for anything in tier 2 — it is a colon-separated
LIST and this puts our `library/` at the front of it. Tier 1 needs
nothing at all, which is what 00 is about.

## TIER 1 — compiled in or preloaded, no import needed

Seventeen libraries answer before the first goal runs -- seven Cicili
modules compiled into the binary, eight of SWI's own, vendored in
`lib/swipl` and read from disk at start-up, and two of cocolog's own
clauses preloaded from the binary's library path, `library(async)`
since 2.8.0 (lesson 54) and `library(print_message)` since 2.16.0
(lesson 56). `use_module` on any of them succeeds instantly and does
nothing, which is why none is written anywhere in this repository.

| file | library | teaches |
|---|---|---|
| 00-the-library-path | — | the two tiers, the four search directories, and how to check which tier something is in |
| 01-lists | `lists` | SWI's list library, and the ones people reimplement by mistake |
| 02-apply | `apply` | `maplist/2..5`, `foldl`, `include`, `exclude`, `partition` |
| 03-files | `files` | paths, globs, `read_file_to_codes/2` — and the stream layer that is not here |
| 04-builtins | `builtins` | the ISO core, `format/2`, `code_type/2`, `must_be/2` |
| 05-dcg | `dcg`, `dcg_basics` | `-->` at library scale, and SWI's `dcg/basics` |
| 06-assoc | `assoc` | an AVL map that is one term |
| 07-pairs | `pairs` | `Key-Value`, and the sort-by-key idiom |
| 08-ordsets | `ordsets` | sets as sorted lists, and why that is the right representation |
| 09-yall | `yall` | `[X]>>Goal`, and when a lambda beats a helper predicate |
| 10-aggregate | `aggregate` | counting and summing without building the list |
| 11-ugraphs | `ugraphs` | graphs as sorted adjacency lists, reachability, `top_sort/2` |

## TIER 2 — on the library path, loaded when asked

| file | library | is | needs |
|---|---|---|---|
| 12-json | `library/json.pl` | a term as JSON, both directions | — |
| 13-xml | `library/xml.pl` | an element tree, both directions | — |
| 14-html | `library/html.pl` | a page as a term, both directions | — |
| 15-http | `library/http.pl` | HTTP/1.1 as a grammar | — |
| 16-httpd | `library/httpd.pl` | a server whose pages are clauses, on a port or a socket file | `tcp`, `thread` |
| 17-tcp | `library/tcp.so` | the socket seam: TCP, and a Unix domain socket as `unix(Path)` | `sh modules/tcp/build.sh` |
| 18-thread | `library/thread.so` | threads and channels sharing nothing, and locks for what they do | `sh modules/thread/build.sh` |
| 19-zigurat | `zigurat` | the database connection, steered from Prolog | a running server |
| 20-curl | `library/curl.so` | an HTTP client, to a URL or down a socket file | libcurl |
| 21-bigint | `library/bigint.so` | integers past 64 bits | a built ZiguratIP |
| 22-torch | `library/torch.so` | Prolog that trains | libtorch |
| 23-sha | `library/sha.so` | digests and HMAC | a built ZiguratIP |
| 24-aes | `library/aes.so` | a block cipher, and what it does not do | a built ZiguratIP |
| 25-der | `library/der.so` | the encoding everything X.509 is made of | a built ZiguratIP |
| 26-x509 | `library/x509.so` | certificates, and the CA that issues them | a built ZiguratIP |
| 27-ca | `library/ca.pl` | a certificate authority, as rules | `x509` |
| 28-tls | `library/tls.so` | a connection that knows who is on it | a built ZiguratIP |
| 29-ray | `library/ray.so` | a game window, 2D, 3D and textures, from clauses | raylib |
| 30-hex | `library/hex.pl` | hexagonal-grid arithmetic | nothing |
| 31-astar | `library/astar.pl` | shortest paths over a graph of goals | nothing |
| 32-process | `library/process.so` | run, capture, spawn, wait, kill | `sh modules/process/build.sh` |
| 33-text | `library/text.so` | grep, sed and the line tools, as clauses | `sh modules/text/build.sh` |
| 34-kbs | `library/kbs.pl` | many knowledge bases from one script | a running server |
| 35-os | `library/os.so` | which system, who am I, cores, environment | `sh modules/os/build.sh` |
| 36-llm | `library/llm.pl` | a language model as a GOAL | `curl`, an API key |
| 37-lint | *(a tool, not a library)* | cocolint: the dialect linter, and why it is clauses | nothing |
| 38-main | `library/main.pl` | a command line as terms: `main/0`, `argv_options/3`, and the `--` that separates a program's arguments from cocolog's | nothing |
| 39-tensor-expr | `library/tensor_expr.pl` | tensor expressions over `library(torch)`: a DCG from an expression to the tensor goals it stands for, `:=` to run them, the composites and optimisers the torch tutorials from 31 on share | `sh modules/torch/build.sh` |
| 40-numpy | `library/numpy.so` | numpy arrays as clauses: the C API behind integer handles, `.npy` files in C, and `np_store`/`np_fetch` into the knowledge base beside `np_save`/`np_load` to a file | a python3 with numpy |
| 42-cowork | `library/cowork.pl` | a crew of workers that outlives the turn | `sh modules/thread/build.sh` |
| 41-opencv | `opencv` | images as handles, a pipeline as a conjunction, an error in OpenCV's words; the doorway to `../opencv/`, twenty-three lessons |
| 47-clay | `library/clay.so`, `library/clay_ray.pl` | a user interface as a term: a tree of boxes laid out by Clay into render commands, hover as a rule, a scroll as a clip that moves; `clay_ray` draws it with raylib | `sh modules/clay/build.sh` (nothing else) |
| 48-stream | `library/stream.so` | files as streams: bytes, UTF-8 characters, lines, terms a clause at a time, formatted text through the engine's own formatter; stdin, stdout, stderr | `sh modules/stream/build.sh` (nothing else) |
| 49-websocket | `library/websocket.pl` | RFC 6455 both ways: the handshake's arithmetic, a frame byte by byte, masking, a session talking to itself; a server is an httpd page that answers `websocket(Goal)`, a client is `ws_open/2` | `tcp`, `stream`; `tls` for `wss://` |
| 50-flowchart | `library/flow/chart.pl`, `library/flow/` | a word count by a grammar charted without running it: modes, how each predicate can end, a panel per call pattern, where each failure goes; the XML an agent reads, and the picture cut to a depth, every builtin drawn by name and never gone inside, while the XML keeps everything. Its comment promises `is det`, and the chart finds the promise broken and names the goal that breaks it: the count can fail. Then a worker thread fed down a channel, charted without starting it: a lane for each thread and what each copies, the channel followed into the thread's receive, the join, and the thread nobody joins found; then a question down one channel with the channel for its answer inside it, followed into the thread that answers, a join waiting for a thread another clause made, and each send tied to the receive that takes it; a clause apart from its predicate's others; tables a program declares as it runs, a call under a catch that takes its absence, and a module of its own read from its Cicili source (`modules(Files)`) | `stream`, and the tables `make modules` writes (`sh tools/flow/build.sh`) |
| 51-flowdebug | `library/flow/debug.pl`, `library/flow/dbg*.pl` | a basket total that fails, run and drawn: the probe and the replay, each call the box it is, no clause even tried for a banana nothing prices, the values that crossed by their source names, the <run> an agent reads with the call the failure began at; then a run of 402 inferences seen through a window of its last 20, its first call placed in its predicate's panel with no box; the run as text, a line a call (`txt(true)`); where its failure got furthest, where the inferences went, where the time went (`time(T)`, a sort one inference of eight hundred and the most time of any), and two runs compared; a checkout that raises over a basket from another file: the calls the exception ended, the else its throw stands in after the condition failed, and the failure it answered, explained into the other file by `own(all)`; and a till whose catch takes that error and refuses the sale with its own: raised in the recovery, and the exception the catch took explained too | `stream`, and library(flow/chart)'s tables |
| 52-template | `library/template.pl` | text with holes: `{{ expression }}` for a value, `if`/`else`, `for` with its `loop` object, `range` in three arities, `upper`/`lower`/`trim`/`length`/`join`/`default`/`str`, and a `query` that runs the program's own predicates once per solution; escaped for text, HTML, XML or JSON; a page compiled once and rendered twice, and a template read from a file; a missing name false in a condition and an error in an output, with every refusal named | — |
| 53-signal | `library/signal.so` | POSIX signals as SWI's `on_signal/3`, `current_signal/3` and `raise_signal/1`: the names and numbers, the handler table, `throw` as a catchable `error(signal(Name, Num), _)` at the engine's next step, `ignore` and `default`, and the REPL's Ctrl+C | `sh modules/signal/build.sh` (nothing else) |
| 54-async | `library/async.pl` | Go's go, yield, await and channels as green threads: a machine sharing the caller's store and name tables, so a child's write is seen by the main thread and the host, a result as the goal instantiated, channels that carry terms, failure and a rethrown exception, and a deadlock the scheduler reports | nothing to build (the green module is compiled in; `library(async)` is tier 1 since 2.8.0, preloaded); `library/async/README.md` |
| 55-regex | `library/regex.so` | PCRE2, the full Perl-compatible engine: lookbehind, named groups and their values, captures with `null` for an unset group, every match, `$1` `${name}` `&` `\1` replacement, split, escape, UTF-8 and UCP, `caseless` and `dotall`, and PCRE2's own compile error in a `catch/3` | `sh modules/regex/build.sh` (needs libpcre2; `pkg-config libpcre2-8`) |
| 56-print_message | `library/print_message.pl` | swipl's `print_message/2`: a message term's text read back with `message_to_string/2` (a format, an ISO error in swipl's words, `Unknown message`), a term of your own given words by `prolog:message//1`, each kind's prefix printed, `message_hook/3` taking a message (the silent kind too), `~N` and the fresh line the console's two streams share, `source_location/2` in a directive, the flag `verbose`, and `sumlist/2` | nothing to load (`library(print_message)` is tier 1 since 2.16.0, preloaded) |
| 57-sort | `lib/swipl/sort.pl` | swipl's `predsort/3`: sort/2 by a comparator of your own, `=` dropping an element, a comparator's second answer as a second sort and `once/1` against it, the errors (a list that is no list named as a type, a comparator nothing defines), and `locale_sort/2` over `collation_key/2` in the C locale's order | nothing to load: the first call of `predsort/3` reads the library, as swipl's autoloader does (3.76.0) |
| 58-distribute | `library/distribute.pl` | one query's search by a pool of workers: `dist_findall/4`, findall/3 by three threads over an embedded store, every answer once in Prolog's order; a query that reads the knowledge base as it stood when it started (`cocolog copy`, a snapshot in one transaction) while another process changes it, and the same goal with `snapshot(false)`; the first error raised as `query_error(Name, Message)`, where a sequential findall/3 raises the ball | `process`; a binary with the embedded store (the default `make`) |
| 59-replicate | `library/replicate.pl` | a knowledge base, and the work suspended in it, kept in a second store: a query two turns into its work in one embedded store, `rep_sync/4` carrying it whole into another (`cocolog dump` and `cocolog restore`: clauses, the suspended machine chunk for chunk, the answers its turns found), `rep_same/2` holding the two byte for byte, a dump cut short refused with the replica as it was, and the first store lost: a pool finishes the query on the replica, every answer once in Prolog's order | `process`, `stream`; a binary with the embedded store (the default `make`) |
| 60-outbox | `library/outbox.pl` | an effect a turn asks for, made after the turn commits: a query whose turns put three invoices as rows of their own transaction (`outbox_put/2`, compiled in), a dispatcher of its own delivering them (`outbox_deliver/3`), a delivery the receiver turns down given back for the next round, a dispatcher killed after it sent a mail and before its mark followed by one that sends it again -- at least once, under one key the receiver knows it by -- the same effect asked for again the same row, and the delivered rows forgotten | `process`, `stream`; a binary with the embedded store (the default `make`) |
| 61-random | `lib/swipl/random.pl` | swipl's library(random), Random numbers: its 16 exports, each claim a goal and the answers swipl 9.0.4 gives it (38 claims, written by the reasoning from the task's specification) | nothing to load: the first call of an export reads the library, as swipl's autoloader does |
| 62-andpar | `library/andpar.pl` | Ciao's `A & B`: a conjunction whose two sides share no unbound variable run at once, the right as a green task, and its answers those of `(A, B)` in their order | nothing beyond library(async), which is always loaded |
| 63-small-libraries | `lib/swipl/option.pl`, `library/gensym.pl`, `library/debug.pl`, `library/strings.pl` | the small libraries ported programs call without a word about it: `option/3` with a default, `gensym/2`, messages of a topic that is off until somebody turns it on, `assertion/1`, a text's lines and a template of `{Names}`; a text read as a stream with `open_string/2` and `read_string/5`; a flag of the program's own | nothing to load: the first call of an export reads its library |
| 64-dicts | the engine's own, and `lib/swipl/dicts.pl` | dicts: `person{name: ann, age: 41}` is one term, a tag and a set of keys; `P.name`, `P.get(phone, none)`, `P.put(age, 42)`, each a call made before the goal it is written in; the predicates that do the same (`dict_pairs/3`, `get_dict/3`, `:<`); rows as facts, options with defaults, two lists of rows joined by `dicts_join/4`; a function of the program's own, `M.scaled(F) := ...` | nothing to load: the first call of an export of library(dicts) reads it |

22 is the introduction to torch; `../tensor/` is the collection. 37 is the
odd one out and says so in its header: cocolint is a TOOL under
`tools/cocolint`, not a library on the path, so there is no
`use_module(library(lint))' and the lesson loads its two halves by plain
path instead.

## THE CONVENTION

**A new library gets a file here in the same commit.** The numbering is
one per library and a gap is visible, which is the point: a library with
no tutorial is a library nobody has demonstrated end to end. Each of the
fifty-nine above found something while being written — a predicate that
did not exist, an arity that was wrong, a return value documented as
`-1/0/1` and actually `<`/`=`/`>`. 37 found an arithmetic slip in its own
claim: it asserted that `halt' begins at offset 3 of `"x halt y"' and the
must/3 answered 2.

Copy any file in here for the shape: a header saying the tier, the
import and the surface; a `main` that walks that surface with `must/3`;
the two helpers repeated at the bottom.

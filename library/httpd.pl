%% library(httpd) -- an HTTP server whose pages are Prolog, in this process.
%%
%% THE POINT IS THE LAST WORD. Zeytun serves a knowledge base over HTTP and
%% is C++; it answers with rows. This answers with whatever a clause can
%% compute, in the same process that holds the store -- so a page sees the
%% knowledge base directly, with no protocol in between, and two cocolog
%% instances can talk to each other in Prolog rather than in JSON about
%% Prolog. That is what makes replicators, gates and peer-to-peer work
%% something you write as clauses instead of something you write around.
%%
%% EVERY PREDICATE IS `httpd_'-PREFIXED, helpers included, for the reason
%% library(http) spells out at length: cocolog has ONE namespace, a
%% library's private names are everybody's, and the first clash is silent.
%%
%% IT IS ALL CLAUSES. The sockets are library(tcp)'s C, the parse is
%% library(http)'s grammar, and everything between them -- routing, path
%% safety, content types, the loop -- is here, in Prolog, where it can be
%% read and tested a predicate at a time.
%%
%%
%% THE SHAPE
%%
%%     httpd_serve(Port, Options)          accept forever
%%     httpd_serve(Port, Options, Count)   accept exactly Count, then stop
%%     httpd_answer(Options, Request, Codes)   a request in, bytes out
%%
%% `httpd_answer/3' touches no socket, which is why the suite can check
%% every routing decision without opening one. The loop is four clauses
%% over it.
%%
%% PORT MAY BE A SOCKET FILE, `unix(Path)' (2.4.0), which library(tcp)
%% binds where a port would be: the server behind nginx's
%% `proxy_pass http://unix:/run/app.sock', or one only the processes that
%% may open the file can reach. Nothing above the transport knows --
%% routing, keep-alive, the pool and websocket pages are the same -- and
%% library(tcp) replaces a socket file a dead server left behind and
%% removes this one's when the server stops. `tls(...)' there is refused
%% by name: on a socket file the file's permissions are the access control.
%%
%% OPTIONS, all with defaults, none required:
%%
%%     root(Dir)          serve static files from here. ABSENT MEANS NO
%%                        STATIC FILES AT ALL -- a server with only pages
%%                        should not have a document root by accident
%%     index(Name)        what a directory answers with  (default index.html)
%%     pages(Bool)        consult httpd_page/3 first     (default true)
%%     concurrency(Mode)  who answers a connection -- one of
%%                          none       accept and answer on this thread
%%                                     (the default)
%%                          thread     one OS thread a connection, each an
%%                                     ISOLATED proof (library/thread)
%%                          thread(N)  N such threads
%%                          green      one green task a connection in the
%%                                     async world (library(async),
%%                                     one store shared by all)
%%                          green(N)   N such tasks
%%                        Bare `thread' and `green' take one worker a core.
%%                        `workers(N)' is the older spelling: workers(0)
%%                        is none, workers(N) is thread(N).
%%     accept_poll(Ms)    green mode's accept wait, default 2: see THE
%%                        ACCEPTOR AND ITS WORKER below
%%     keep_alive(Bool)   persistent connections           (default true)
%%     max_keep_alive(N)  requests one connection may make (default 100)
%%     keep_alive_timeout(Ms)  idle wait for the next request  (default 2000)
%%     page_limit(N)      inferences ONE page may spend    (default 1000000)
%%     again(N)           times a page is run again, its writes rolled back,
%%                        where another request took a fact it took: see TWO
%%                        REQUESTS THAT TAKE ONE FACT below (default 3 for GET
%%                        and HEAD, 0 for any other method; never in a green
%%                        pool, nor for a request that asks for a websocket).
%%                        What the page has committed for itself by then stands
%%                        and is done again: give 0, or leave the commit to the
%%                        server
%%     max_file(Bytes)    larger is 413, not a slow 200  (default 1 MiB)
%%     max_request(Bytes) larger is refused              (default 64 KiB)
%%     read_timeout(Ms)   per read while a request arrives    (default 5000)
%%     accept_timeout(Ms) how long the loop waits for a client (default 1 hour)
%%
%%
%% A PAGE IS A FILE OF CLAUSES, and it claims a path:
%%
%%     %% pages/hello.pl
%%     httpd_page('/hello', _Request, reply(200, [], 'hi')).
%%
%%     httpd_page('/who', request(_,_,Query,_,_,_), reply(200, [], Answer)) :-
%%         memberchk(name-N, Query),
%%         atom_concat('hello ', N, Answer).
%%
%% A PAGE MAY ANSWER `websocket(Goal)' INSTEAD, and is given the connection
%% (library(websocket)): the handshake is checked, the 101 sent, and
%% `call(Goal, WS)' runs for the life of the session. `websocket(Goal,
%% Options)' names the subprotocols the page speaks. Asked for without a
%% handshake, such a path answers 426.
%%
%%     httpd_page('/echo', _, websocket(echo)).
%%
%% Load it with `use_module('/path/to/hello.pl')' -- as a MODULE and not a
%% consult, which matters in every arrangement but --local: a module's
%% clauses are muted, so they belong to this process and are never written
%% through to the shared knowledge base. A page consulted instead of loaded
%% would be saved into the database, come back on every fetch, and be
%% listed as somebody's own program.
%%
%% THE TWO POOLED MODES DIFFER IN WHAT A REQUEST IS, and that is the whole
%% choice between them.
%%
%% `concurrency(thread(N))' -- and the older `workers(N)' -- gives each
%% connection an ISOLATED PROOF: fresh machine, fresh store, its own
%% database connection, one transaction. THAT IS ALSO ITS PRICE: a fresh
%% store is filled from the process-wide MODULE REGISTRY, which
%% `use_module' writes and a consult does not, so a page that was
%% consulted, or asserted, or written in the file handed to `cocolog run'
%% lives in the parent's store only and a worker looking for
%% `httpd_page/3' finds nothing -- a silent 404, in a server that served
%% the page a moment before with no pool. `workers(0)' and
%% `concurrency(none)' serve it perfectly well, which is what makes this
%% easy to meet in a demo and lose the moment a pool is added.
%%
%% `concurrency(green(N))' runs the SAME pool over library(async): the
%% accept loop is the world's main task and each connection is a green
%% task, all over the ONE store the world shares (2.9.0). The consequences
%% are the shared store's, and are stated so nobody has to discover them:
%%
%%   * a page may be consulted, asserted or loaded -- anything the parent
%%     can see, the tasks see, because it is the same store;
%%   * a request is NOT a transaction. There is no fresh store and no
%%     per-request commit or rollback: a write a page makes is the world's
%%     write, visible as it lands, and a page that throws after writing
%%     leaves the write. Thread mode (or no pool) is the mode for a
%%     request that must be all-or-nothing;
%%   * a task that BLOCKS, in a socket read or a slow page, holds its
%%     worker -- a green task's foreign call is not preemptible, and
%%     keep-alive gives every idle connection a task sitting in a read.
%%     A pool of N can be held by N idle keep-alive clients; N is worth
%%     more than the number of long polling or websocket pages expected;
%%   * the acceptor is the world's main task, on worker 0, and a green
%%     task is pinned to the worker it was born on: the pool's tasks are
%%     born on the workers beside it, so N must leave that one out (bare
%%     `green' is the world's count minus one, and green(N) is refused,
%%     by name, for N at or above the world's count). A page that spawns
%%     tasks of its own with `go/1,2' can pin one to worker 0, where it
%%     waits for the next connection.
%%
%% THE ACCEPTOR AND ITS WORKER -- why `accept_poll' exists. A store write
%% takes the world's barrier and waits for every worker's acknowledgement
%% (lib/green.cicili), but not for a worker inside a declared foreign
%% call, and since 3.64.4 `tcp_accept' and `tls_accept' are declared. Through
%% 3.64.3 they were not, and an acceptor that waited out the hour-long
%% default stopped every write in the world -- a page's assert, and far
%% more often the FIRST COMPILE of a clause a worker selects (a compile is
%% a write in the one store): the poll was what bounded that, each compile
%% waiting up to one poll, and the first request to a fresh store cost
%% 6.1 to 7.5 s at a poll of 100 ms and 0.06 to 0.11 s at 2. It costs
%% 0.009 to 0.011 s at either now. WHAT THE POLL STILL DOES: the acceptor
%% holds its worker for as long as it waits, and a task pinned there (a
%% page's go/1,2 can pin one) runs only when the acceptor lets it, so
%% green mode accepts with `accept_poll' milliseconds of patience (2 by
%% default) and YIELDS after every accept and every expiry; the server is
%% idle-polled 1/accept_poll of a second.
%%
%% A REQUEST THAT WRITES does not wait for a worker held in a socket's wait
%% either -- an idle keep-alive read is one, up to keep_alive_timeout --
%% since 3.64.4 (tcp_read/4's wait is declared too); it still waits for a
%% worker in any call that is not, the green model's stated limit. The
%% thread pool has no such coupling.
%%
%% REGISTER THE PAGES BEFORE THE POOL STARTS, for the reason
%% library(thread) gives: `use_module' writes that registry, and a thread
%% reading it while another writes is the one unguarded thing there. A
%% directive at the top of the file that calls `httpd_serve/2' is exactly
%% the right place. (Green mode does not read the registry -- its tasks
%% share the parent's store -- but registering pages before any pool
%% starts keeps one program the same program in all three modes.)
%%
%% ONE NAMESPACE IS THE DISPATCH MECHANISM, not a problem to work around.
%% Every page adds clauses to the same `httpd_page/3', each guarded by its
%% own path, and the server simply calls it. Loading two pages merges their
%% clauses, which is exactly what a router is. What it also means is that
%% pages are NOT isolated from each other: what one asserts, the next sees.
%% They are parts of one program that happen to live in separate files.
%%
%% A page that FAILS is a 404 -- it did not claim the path, so the static
%% half gets its turn. A page that THROWS is a 500 and does not fall
%% through, because an error is a page saying "this is mine and it broke".
%% A page that LOOPS is a 500 as well, after page_limit inferences: see the
%% ceiling below, which is what keeps one bad page from ending the server.
%%
%%
%% WHERE IT IS STRICT, and every one of these is a decision:
%%
%%   `.pl' IS NEVER A STATIC FILE. Not when pages are off, not when no page
%%   claims the path, not ever. This is the one that would have been a real
%%   vulnerability: a page nobody routed would otherwise fall through to the
%%   static half and SERVE ITS OWN SOURCE -- the classic misconfiguration
%%   that hands out database credentials. A .pl path no page answers is 404.
%%
%%   `..' IS RESOLVED AND THEN REFUSED IF IT ESCAPES. Not stripped, not
%%   rejected on sight: `/a/../b' is `/b' as RFC 3986 says, and a `..' with
%%   nothing left to pop is a 400. Stripping would turn `/a/../../etc' into
%%   `/a/etc' and quietly serve the wrong file; rejecting every `..' would
%%   break a legitimate relative URL a browser resolved for us.
%%
%%   THE PATH IS ALREADY DECODED when it gets here -- library(http) decodes
%%   it -- so `/..%2f..%2fetc/passwd' arrives as `/../../etc/passwd' and
%%   meets the same rule. A server that checked for `..' BEFORE decoding
%%   would see none in that request and serve the file.
%%
%%   AN UNKNOWN EXTENSION IS `application/octet-stream'. A browser renders
%%   what it is told; guessing text/html for an unknown upload is how a
%%   file server becomes a cross-site-scripting host.
%%
%%   HEAD SENDS THE HEADERS GET WOULD, Content-Length included, and no
%%   body. Answering HEAD with a zero Content-Length -- the easy way to
%%   write it -- lies to every client that asks how big a file is.
%%
%%
%% THE CEILING IS WHY THIS IS SAFE TO POINT AT A NETWORK AT ALL. Everything
%% else here is about not handing out files; the ceiling is about still
%% being running afterwards. `call_limited/3' is cocolog's own -- NOT SWI's
%% `call_with_inference_limit/3' (cocolog's too since 3.73.0), which raises
%% inside the goal and keeps its choice points, where this stops the
%% goal's search and commits to its first solution: a page's search
%% stops with no catch of its own asked.
%%
%% KEEP-ALIVE, AND WHAT IT COSTS HERE. Connections persist by default,
%% RFC 7230 section 6.3 in both directions: HTTP/1.1 unless the client says
%% `Connection: close', HTTP/1.0 only if it asks. Pipelined requests work,
%% because library(http)'s http_request/3 hands back what was not this
%% request and the loop parses that before touching the socket again.
%%
%% BUT THIS SERVER TAKES ONE CONNECTION AT A TIME, so a persistent
%% connection is a connection nobody else can have. That is worth stating
%% plainly rather than burying: with the defaults a single client can hold
%% the server for max_keep_alive x keep_alive_timeout -- 100 x 2s -- doing
%% nothing at all.
%%
%% It is not, however, a new exposure. Without keep-alive the same client
%% opens a connection, says nothing, and holds it for read_timeout; then
%% does it again. Keep-alive changes the constant, not the shape. THE
%% EXPOSURE IS THE SINGLE CONNECTION, and the fix for it is concurrency,
%% which this file does not have. The short idle timeout is what keeps the
%% constant small in the meantime, and `keep_alive(false)' turns the whole
%% thing off for anyone who would rather pay the handshakes.
%%
%% HTTPS IS ONE OPTION, AND ONLY THE TRANSPORT CHANGES:
%%
%%     httpd_serve(9443, [ tls([ certificate('node.crt'),
%%                               key('node.key'),
%%                               authority('ca.crt'),
%%                               client_auth(none) ]),
%%                         concurrency(thread(4)) ]).
%%
%% Everything above the socket is untouched -- routing, keep-alive, the
%% path rules, `httpd_answer/3' -- because a connection became a TAGGED
%% TERM, `plain(S)' or `secure(S)', and five predicates dispatch on the
%% tag. That is the whole of it: there is no second loop and no second
%% server.
%%
%% AND A SECURE CONNECTION KNOWS WHO IS ON IT. With `client_auth(required)'
%% -- library(tls)'s default -- the peer's certificate is checked against
%% the authority before a byte moves, and what it says arrives as two
%% SYNTHETIC HEADERS a page reads like any other:
%%
%%     httpd_page('/ledger', Request, reply(200, [], done)) :-
%%         http_header(Request, 'Tls-Peer-Permissions', Granted),
%%         atomic_list_concat(Gs, ',', Granted),
%%         member(G, Gs), ca_covers(G, 'ledger.write').
%%
%% THEY ARE STRIPPED FROM WHAT THE CLIENT SENT, first, every time. A
%% client may send any header it likes, `Tls-Peer-Subject' included, and a
%% server that merely added its own would leave two -- with the client's
%% first, which is the one `http_header/3' finds. That is the standard
%% reverse-proxy hole and it is closed here by removing them before the
%% real ones go on. On a PLAIN connection they are stripped and not
%% replaced, so a page that trusts them cannot be fooled by moving it to
%% port 80.
%%
%% WHAT IT IS NOT: there is no chunked encoding (library(http) refuses it
%% on the way in too). And it answers one connection at a time unless
%% concurrency(thread(N)) or concurrency(green(N)) says otherwise; of two
%% requests that then take one fact, the second is again(N)'s, above.

%% BOTH HALVES ARE LOADABLE MODULES NOW. library(tcp) used to be compiled
%% into the binary and always present; it lives in modules/tcp and is asked
%% for like anything else. A directive that names a library this build does
%% not carry is REPORTED, in SWI's words, and the load goes on -- see
%% lib/library.cicili; it was silent before 1.8.39 -- so a cocolog without
%% tcp.so beside it says so at load and fails at the first tcp_listen, which
%% is the same shape library(curl) has always had.
:- use_module(library(tcp)).
:- use_module(library(http)).
%% HTTPS: the same directive discipline. `library(tls)' is a loadable
%% module against a BUILT ZiguratIP, and a cocolog with no tls.so reports
%% it, still loads this file and still serves plaintext. Asking for
%% `tls(...)' without it throws, by name, at the first listen.
:- use_module(library(tls)).
%% Only `concurrency(thread...)' needs it, and a cocolog with no thread.so
%% reports it, still loads this and still serves, single-threaded. Asking
%% for a thread pool without it throws, by name, rather than failing.
:- use_module(library(thread)).
%% `concurrency(thread)' and `concurrency(green)' with no count take one
%% worker a core, and the core count is library(os)'s (os_cpus/1). Without
%% os.so the load reports it and the pool falls back to four; an explicit
%% count needs neither.
:- use_module(library(os)).
%% A page that answers `websocket(Goal)' is handed the connection: clauses
%% only, always present, so this one is never missing.
:- use_module(library(websocket)).

%% ---- the transport ----------------------------------------------------
%%
%% FIVE PREDICATES, AND A CONNECTION IS A TAGGED TERM. `plain(S)' is a
%% library(tcp) handle and `secure(S)' a library(tls) one; a LISTENER
%% carries its credentials too, because accept is where they are needed
%% and threading them through four call sites separately is how one of
%% them ends up plaintext.
%%
%% THE TAG SURVIVES A CHANNEL, which is what makes the worker pool work
%% unchanged: a channel copies in canonical text, and `secure(7)' reads
%% back on another machine exactly as `7' did.
%%
%% NOTHING ABOVE THIS BLOCK KNOWS WHICH IT HAS. That is the point of
%% doing it as a term rather than a flag: the conversation loop, the
%% keep-alive rule and the router are the same code on both, so HTTPS
%% cannot drift away from HTTP by being maintained separately.

httpd_transport(Options, Transport) :-
    (   memberchk(tls(Creds), Options)
    ->  Transport = secure(Creds)
    ;   Transport = plain
    ).

httpd_sock_listen(plain, Port, plain(S)) :-
    tcp_listen(Port, S).
httpd_sock_listen(secure(_), unix(Path), _) :- !,
    throw(error(domain_error(tcp_port, unix(Path)),
                'httpd: tls(...) listens on a TCP port, and a socket file''s permissions are its access control')).
httpd_sock_listen(secure(Creds), Port, secure(S, Creds)) :-
    %% A CLEARER FAILURE THAN `unknown procedure'. Without tls.so the
    %% directive above stayed quiet, so the first sign would be
    %% `tls_listen/2' not existing -- which names a predicate and not the
    %% missing build step. Caught around the REAL call rather than a probe:
    %% `current_predicate/1' answers about the knowledge base and a
    %% module's predicates are not clauses in it, so it says no for a
    %% library that is loaded and working -- and a probe call with a
    %% throwaway port raises `domain_error(port_number, 0)' from the
    %% library that IS there, which is worse than the error it was
    %% guarding against.
    catch(tls_listen(Port, S),
          error(existence_error(procedure, _), _),
          throw(error(existence_error(procedure, tls_listen/2),
                      'httpd: tls(...) needs library(tls) -- sh modules/tls/build.sh'))).

httpd_sock_accept(plain(S), Timeout, plain(C), Peer) :-
    tcp_accept(S, Timeout, C, Peer).
httpd_sock_accept(secure(S, Creds), Timeout, secure(C), Peer) :-
    %% A REFUSED HANDSHAKE FAILS, exactly as a timeout does, and the
    %% accept loop treats them alike -- which is right: neither is this
    %% server's business, and a stranger knocking must not end the
    %% service for everybody else. `tls_why/1' has the reason for a
    %% caller that wants to log it.
    tls_accept(S, Timeout, Creds, C, Peer).

httpd_sock_read(plain(C), Max, Timeout, Codes) :-
    tcp_read(C, Max, Timeout, Codes).
httpd_sock_read(secure(C), Max, Timeout, Codes) :-
    tls_read(C, Max, Timeout, Codes).

httpd_sock_write(plain(C), Codes) :- tcp_write(C, Codes).
httpd_sock_write(secure(C), Codes) :- tls_write(C, Codes).

httpd_sock_close(plain(C)) :- tcp_close(C).
httpd_sock_close(secure(C)) :- tls_close(C).

%% ---- who is on the connection -----------------------------------------
%%
%% THE HANDSHAKE ALREADY ANSWERED THIS. A peer's certificate was checked
%% against the authority before a byte moved, so this is not an extra
%% round trip and not a lookup -- it is reading back what TLS settled.
%%
%% ON A PLAIN CONNECTION THERE IS NOBODY, and that is stated rather than
%% left implicit: `httpd_peer/3' fails, the two headers are stripped and
%% not replaced, and a page that requires them is closed to port 80 by
%% construction.
httpd_peer(secure(C), Subject, Permissions) :-
    tls_peer_subject(C, Subject),
    tls_peer_permissions(C, Ps),
    (   Ps == []
    ->  Permissions = ''
    ;   atomic_list_concat(Ps, ',', Permissions)
    ).

%% RESERVED, AND STRIPPED FIRST. `library(http)' downcases every header
%% name it reads, so a client's `Tls-Peer-Subject' arrives as
%% `tls-peer-subject' and these two clauses find it wherever it came from.
httpd_reserved_header('tls-peer-subject').
httpd_reserved_header('tls-peer-permissions').

httpd_strip_reserved([], []).
httpd_strip_reserved([N-V|Hs], Out) :-
    (   httpd_reserved_header(N)
    ->  Out = Rest
    ;   Out = [N-V|Rest]
    ),
    httpd_strip_reserved(Hs, Rest).

%% The request a page actually sees. The client's own attempt at these
%% names is removed on BOTH transports; the real ones are added only on a
%% secure connection that has a peer.
httpd_identify(C, request(M, P, Q, V, Hs, B), request(M, P, Q, V, Out, B)) :-
    httpd_strip_reserved(Hs, Clean),
    (   httpd_peer(C, Subject, Permissions)
    ->  Out = ['tls-peer-subject'-Subject,
               'tls-peer-permissions'-Permissions | Clean]
    ;   Out = Clean
    ).

%% ---- the loop ---------------------------------------------------------

%% httpd_serve(+Port, +Options) is det.
%% Accepts until something stops it. `Count' of -1 is what "forever" is
%% spelt as below, so the two arities are one loop.
httpd_serve(Port, Options) :- httpd_serve(Port, Options, -1).

httpd_serve(Port, Options, Count) :-
    httpd_concurrency(Options, Mode),
    httpd_serve_mode(Mode, Port, Options, Count).

%% THE MODE, RESOLVED ONCE: `concurrency(...)' is the name, `workers(N)' the
%% older spelling for the same thing, and giving both is refused by name
%% rather than letting one win silently.
httpd_concurrency(Options, Mode) :-
    (   memberchk(concurrency(M0), Options)
    ->  (   memberchk(workers(_), Options)
        ->  throw(error(domain_error(httpd_concurrency, concurrency),
                        'httpd: give concurrency(...) or workers(N), not both'))
        ;   httpd_mode(M0, Mode)
        )
    ;   httpd_option(workers(W), Options, 0),
        (   W > 0
        ->  Mode = thread(W)
        ;   Mode = none
        )
    ).

httpd_mode(none, none) :- !.
httpd_mode(thread, thread(W)) :- !,
    httpd_cores(W).
httpd_mode(thread(N), thread(N)) :- !,
    httpd_count(N, 'concurrency(thread(N))').
httpd_mode(green, green(W)) :- !,
    async_workers(World),
    W is World - 1,
    httpd_green_count(W).
httpd_mode(green(N), green(N)) :- !,
    httpd_count(N, 'concurrency(green(N))'),
    httpd_green_count(N).
httpd_mode(M, _) :-
    throw(error(domain_error(httpd_concurrency, M),
                'httpd: concurrency(none | thread | thread(N) | green | green(N))')).

httpd_count(N, _) :- integer(N), N > 0, !.
httpd_count(N, _Which) :-
    throw(error(domain_error(httpd_concurrency, N),
                'httpd: the worker count of concurrency/1 is a positive integer')).

%% A GREEN TASK IS PINNED TO THE WORKER IT WAS BORN ON and the acceptor is
%% the world's main task on worker 0, so a pool of N tasks needs N workers
%% BESIDE that one. At or above the world's count, one of the pool's tasks
%% lands on worker 0 and waits out the accept -- refused here, where it can
%% be said, rather than hanging a connection later. The count is the
%% world's, not the machine's: async_workers/1 answers it as async_run/1
%% will take it (COCOLOG_GREEN_WORKERS, else the cores, 256 at most).
httpd_green_count(N) :-
    async_workers(World),
    (   N >= World
    ->  throw(error(domain_error(httpd_concurrency, green(N)),
                    'httpd: concurrency(green(N)) needs N below the green world''s worker count; the acceptor owns one worker'))
    ;   N > 0
    ->  true
    ;   throw(error(domain_error(httpd_concurrency, green(N)),
                    'httpd: a one-worker green world has no worker beside the acceptor'))
    ).

%% THE MACHINE'S CORES, the same source library(async) sizes its world
%% from. library(os) is a loadable module; without it, a modest pool.
httpd_cores(W) :-
    (   catch(os_cpus(N), _, fail)
    ->  W = N
    ;   W = 4
    ).

httpd_serve_mode(none, Port, Options, Count) :-
    httpd_alone(Port, Options, Count).
httpd_serve_mode(thread(W), Port, Options, Count) :-
    prewarm(_),
    httpd_pool(Port, Options, Count, W).
httpd_serve_mode(green(W), Port, Options, Count) :-
    httpd_green_pool(Port, Options, Count, W).

%% PRE-WARMED BEFORE THE THREAD POOL STARTS. Every request
%% through `httpd_pool/4' is a `run_isolated/2' proof on a FRESH store, and a
%% fresh store asks the backend once per predicate the proof calls. Measured
%% over the binary protocol on a page that reads one row: 52 predicates asked
%% a request and 6.06 ms of a 10.47 ms request spent inside the fetch hook --
%% and 51 of the 52 are predicates a MODULE defines, which the knowledge base
%% has no rows for and never will while the process runs.
%%
%% `prewarm/1' asks about those once, here, in the parent, and remembers the
%% ones the backend had nothing for; lib/kb.cicili carries what it costs if
%% the assumption is wrong. `httpd_alone/3', whose store is the process's own
%% and lives for the life of the server, would ask once in any case -- but a
%% predicate that is called first when the knowledge base is away is asked for
%% then, and raises: those that answer a visitor 503 and tell the operator why
%% are such (4.2.1). Through 4.2.0 a server whose knowledge base went away
%% closed every connection with no reply, and said nothing.

httpd_alone(Port, Options, Count) :-
    prewarm(_),
    httpd_transport(Options, T),
    httpd_sock_listen(T, Port, S),
    (   httpd_loop(S, Options, Count)
    ->  httpd_sock_close(S)
    ;   httpd_sock_close(S), fail
    ).

%% A LISTENER IS CLOSED LIKE A CONNECTION, and can be: `plain(S)' and
%% `secure(S, Creds)' both reduce to a slot, and the credentials on the
%% secure one are ignored by the close.
httpd_sock_close(secure(S, _)) :- tls_close(S).

%% ---- the worker pool --------------------------------------------------

%% ONE THREAD ACCEPTS, N ANSWER. The accepting thread does nothing but
%% take connections and post them; each worker takes one and holds it for
%% the whole conversation, keep-alive included. That split is the point:
%% accepting is the one thing that MUST be serialised -- library(tcp)'s
%% handle table hands out slots and nothing guards the allocation -- and
%% it is also the one thing that costs nothing.
%%
%% A HANDLE CROSSES THREADS BECAUSE IT IS NOT A DESCRIPTOR. library(tcp)
%% keeps `coco_t_fd[256]' at file scope in its .so, so a handle is an
%% index into a table the whole PROCESS shares, and a worker can read and
%% write a connection the accepting thread opened. Only the accepting
%% thread ever allocates a slot; a worker only uses one and closes it.
%%
%% A WORKER HAS THE KNOWLEDGE BASE, and getting there is what
%% `coco_m_kb_install' in lib/module.cicili exists for. A thread used to
%% be a `--local' proof whatever the parent was, because `db' is
%% thread-local and null on a new one; now the composition root hands each
%% thread A CONNECTION OF ITS OWN, in whatever arrangement the process was
%% started with -- which is the `swarm' command's rule, and the only one
%% that works, because two threads through one Zigurat connection is a
%% wedge this project has already spent a day on.
%%
%% ONE TRANSACTION PER REQUEST, see httpd_settle below. It has to be per
%% request and not per worker: a worker's goal is the whole loop.
%%
%% THE POOL IS NOT FASTER AT ONE CONNECTION AT A TIME. It is what stops
%% one slow request holding every other client, which is what the
%% single-connection loop could not do and what the keep-alive note in
%% this header called the real exposure.
%%
%% AND THE PAGES MUST BE A MODULE, which is the one thing a pool asks of
%% the program above it. See the note by `httpd_page/3' at the top: a
%% worker's store is filled from the module registry, so a page that was
%% consulted rather than loaded is a 404 with nothing in the log.
httpd_pool(Port, Options, Count, W) :-
    httpd_transport(Options, T),
    httpd_sock_listen(T, Port, S),
    (   catch(channel_new(W, Ch), _, fail)
    ->  true
    ;   httpd_sock_close(S),
        throw(error(existence_error(procedure, channel_new/2),
                    'httpd: concurrency(thread(N)) needs library(thread) -- sh modules/thread/build.sh'))
    ),
    thread_pool(W, httpd_worker(Ch, Options), Ids),
    (   httpd_accept_loop(S, Ch, Options, Count) -> true ; true ),
    %% CLOSING THE CHANNEL IS HOW A WORKER IS TOLD TO STOP. recv on a
    %% closed empty channel fails, the worker's loop ends, and the join
    %% returns -- no sentinel value, no flag anybody has to remember.
    channel_close(Ch),
    thread_join_all(Ids),
    httpd_sock_close(S).

%% The accepting thread. It never reads a socket and never answers one:
%% everything it does is bounded, so a slow client cannot hold the accept.
httpd_accept_loop(_, _, _, 0) :- !.
httpd_accept_loop(S, Ch, Options, N) :-
    httpd_option(accept_timeout(AT), Options, 3600000),
    httpd_sock_accept(S, AT, C, _Peer),
    !,
    %% THE TAG CROSSES THE CHANNEL. A channel copies in canonical text, so
    %% `conn(secure(7))' reads back on the worker's machine exactly as
    %% `conn(7)' did -- and the worker calls the same five predicates
    %% without knowing which transport it was handed.
    channel_send(Ch, conn(C)),
    (   N < 0
    ->  N1 = N
    ;   N1 is N - 1
    ),
    httpd_accept_loop(S, Ch, Options, N1).
httpd_accept_loop(_, _, _, _).

%% A worker: take a connection, hold it for the whole conversation, close
%% it, take another. RECURSION rather than a failure-driven loop, for the
%% reason library(thread)'s own channel_forall carries in its comment --
%% recv is semidet, so `..., fail' would do exactly one round.
%%
%% EACH CONNECTION IS ITS OWN TURN, and that is not a refinement -- it is
%% what makes a pooled server correct at all. A worker's goal runs for the
%% life of the server, and a store CACHES: the first time a proof asks for
%% `visit/1' the store fetches its clauses, marks the predicate loaded and
%% never asks again. Two workers that each answer a write then hold two
%% divergent pictures of the same predicate: what one's visitor wrote the
%% other's never sees. (Through 4.2.1 the second's commit wrote its stale copy
%% over the first's row as well: three POSTs one after another through a pool
%% of three left TWO facts in the database.)
%%
%% `run_isolated/2' is library(thread)'s name for what a thread already
%% does -- a fresh machine, a fresh store, a fresh connection through
%% `coco_m_kb_install' -- so a request begins with no cache and ends with
%% its own commit. Nesting is safe: the composition root saves and
%% restores the thread's previous connection round the inner one.
%%
%% THE SOCKET IS CLOSED INSIDE the isolated proof, because the handle is a
%% process-wide table index and the inner machine can use it exactly as
%% the outer one could. Closing it out here as well would close a slot
%% another worker had since been given.
httpd_worker(Ch, Options) :-
    channel_recv(Ch, conn(C)),
    !,
    catch(( run_isolated(httpd_one(C, Options), Status), httpd_run_told(Status, C, Options) ), _, true),
    httpd_worker(Ch, Options).
httpd_worker(_, _).

%% what a request wrote after its last reply -- a websocket's conversation --
%% is committed as its run ends, with nobody left to be told but the operator.
%% And one whose knowledge base could not be opened -- the server is away -- has
%% not run at all, and its client waits: a 503 (4.2.0). Through 4.1.1 it ran with
%% no knowledge base, and what it wrote was confirmed and kept nowhere
httpd_run_told(true, _, _) :- !.
httpd_run_told(false, _, _) :- !.
httpd_run_told('the knowledge base could not be opened', C, Options) :-
    !,
    httpd_option(max_request(MR), Options, 65536),
    httpd_option(read_timeout(RT), Options, 5000),
    catch(( httpd_read_request(C, MR, RT, [], Request, _) -> true ; true ), _, true),
    httpd_response(Request, 503, ['Connection'-close], 'the server could not reach its knowledge base', Out),
    catch(httpd_sock_write(C, Out), _, true),
    catch(httpd_sock_close(C), _, true).
httpd_run_told(Why, _, _) :- httpd_refused(Why).

%% ---- the green pool ---------------------------------------------------

%% THE SAME SHAPE OVER library(async): the accept loop is the world's MAIN
%% TASK and N green tasks receive connections from a green channel. The
%% sockets are library(tcp)'s process-wide handles, so a handle crosses
%% into the world as an integer and the tasks read and write it exactly as
%% a thread would; the tag `conn(plain(7))' survives the channel's copy.
%%
%% WHAT IS DIFFERENT FROM THE THREAD POOL IS THE STORE (2.9.0): there is
%% ONE, the parent's, and every task runs over it. So a request is not an
%% isolated proof -- no fresh machine, no per-request transaction, no
%% rollback -- and pages may be consulted as well as loaded, because the
%% store a task sees is the store the page was written into. The header
%% states the consequences where a reader meets them; this is the code.
%%
%% WHY A CHANNEL AND NOT go/1 PER CONNECTION: a pool bounds the tasks a
%% server runs. `go/1' per connection would let a thousand keep-alive
%% clients become a thousand blocked tasks, 1024 is the world's ceiling,
%% and a task blocked in a read holds its worker either way.
%%
%% AND WHY IT IS ONE async_run: channels, tasks and the world itself exist
%% only inside it -- `channel/1,2' outside one says "needs async_run/1" --
%% so the whole server, acceptor and workers, is the main goal of a world
%% whose end is the server's end.

httpd_green_pool(Port, Options, Count, W) :-
    httpd_transport(Options, T),
    httpd_sock_listen(T, Port, S),
    (   catch(async_run(httpd_green_world(S, Options, Count, W)), E,
              ( httpd_sock_close(S), throw(E) ))
    ->  httpd_sock_close(S)
    ;   httpd_sock_close(S),
        fail
    ).

httpd_green_world(S, Options, Count, W) :-
    channel(64, Ch),
    httpd_green_spawn(W, Ch, Options, Ids),
    %% THE ACCEPTOR IS THIS TASK, and its end is the world's: when the
    %% accept loop returns, the channel closes, the workers drain what they
    %% hold and end, and await_all joins them -- as thread mode closes its
    %% channel and joins.
    catch(httpd_green_accept(S, Ch, Options, Count), _, true),
    channel_close(Ch),
    catch(await_all(Ids), _, true).

httpd_green_spawn(0, _, _, []) :- !.
httpd_green_spawn(W, Ch, Options, [Id|Ids]) :-
    W > 0,
    go(httpd_green_worker(Ch, Options), Id),
    W1 is W - 1,
    httpd_green_spawn(W1, Ch, Options, Ids).

httpd_green_accept(_, _, _, 0) :- !.
httpd_green_accept(S, Ch, Options, Count) :-
    httpd_option(accept_poll(Poll), Options, 2),
    httpd_sock_accept(S, Poll, C, _Peer),
    !,
    catch(channel_send(Ch, conn(C)), _, true),
    %% A TURN FOR THE WORKER: the tasks pinned to it run while the
    %% acceptor yields, and a task that never yields gives them none.
    yield,
    (   Count < 0
    ->  N1 = Count
    ;   N1 is Count - 1
    ),
    httpd_green_accept(S, Ch, Options, N1).
httpd_green_accept(S, Ch, Options, Count) :-
    %% THE POLL EXPIRED. No client, and the worker is still wanted: yield,
    %% then wait again -- see THE ACCEPTOR AND ITS WORKER in the header.
    yield,
    httpd_green_accept(S, Ch, Options, Count).

%% A green worker: recv, answer the whole conversation, close, recv again.
%% `channel_send' fails when the channel was closed under it, which is how
%% the accept loop's end reaches a worker that was between requests.
httpd_green_worker(Ch, Options) :-
    channel_recv(Ch, conn(C)),
    !,
    catch(httpd_green_one(C, Options), _, true),
    httpd_green_worker(Ch, Options).
httpd_green_worker(_, _).

%% HTTPD_SETTLE IS DELIBERATELY NOT CALLED HERE. The world has one store
%% and its writes are its own as they land (lib/green.cicili's barrier);
%% a commit from this task would settle its WORKER THREAD's session, which
%% a sibling task, preempted mid-request, may share. A request that must be
%% one transaction is thread mode's or none mode's.
httpd_green_one(C, Options) :-
    catch(httpd_transact(C, [settled(no)|Options]), _, true),
    catch(httpd_sock_close(C), _, true).

%% One connection, from inside its own turn. FAILING IS HOW THE ROLLBACK
%% IS ASKED FOR: run_isolated tells the connection whether the goal proved,
%% and a request that broke must not leave half its writes behind. The
%% socket closes on both paths, before the outcome is decided.
httpd_one(C, Options) :-
    (   catch(httpd_transact(C, Options), _, fail)
    ->  catch(httpd_sock_close(C), _, true)
    ;   catch(httpd_sock_close(C), _, true),
        fail
    ).

%% ---- one transaction per request --------------------------------------

%% THE PROJECT'S OWN RULE FOR A TURN, applied to a request. A worker's
%% goal is the WHOLE loop -- it runs until the channel closes -- so
%% without this its connection would commit once, at shutdown: a page's
%% write would be invisible to every other process until the server
%% stopped, and its reads would be a snapshot taken when the thread
%% started. Neither is a server.
%%
%% A REQUEST THAT BROKE ROLLS BACK, and "broke" means an error escaped
%% httpd_transact -- not that a page threw. A page that throws is answered
%% 500 and that 500 was served successfully, so it commits: the reply is
%% the outcome, and a page which wrote before raising chose to.
%%
%% SILENT WITHOUT A DATABASE. `zigurat_commit' raises in --local, where
%% there is no connection to settle and nothing to say about it.
%%
%% THE POOLED PATH DOES NOT COME HERE. A worker's request is an isolated
%% proof and its connection is settled by whoever opened it -- see
%% httpd_worker. This is the single-threaded loop's own settlement, where
%% the process's one connection is the only one there is.
%%
%% AND A PAGE'S zigurat_auto_commit/1 IS ITS REQUEST'S (4.0.5): the connection
%% is the next visitor's too, whose page may count on both of its writes or
%% neither.
%%
%% AND A COMMIT THAT WAS REFUSED IS ROLLED BACK (4.1.0), or the store would
%% refuse the next visitor's for this one.
%%
%% ONE REFUSAL IS TOLD ONCE (4.2.1). Where the last reply was its 503, nothing of
%% the conversation is left to commit, but of the server itself there may be: the
%% file it was started from, whose clauses go with the first transaction that is
%% rolled back, comes to the store with the next. It is tried, and is nobody's
%% loss if the disk is full still.
httpd_settle(ok) :-
    catch(nb_getval('$httpd_kept', false), _, fail),
    !,
    nb_setval('$httpd_kept', true),
    ( catch(zigurat_commit, _, fail) -> true ; catch(zigurat_rollback, _, true) ).
httpd_settle(ok) :-
    httpd_commit(Kept),
    ( Kept = refused(E) -> httpd_refused(E) ; true ).
httpd_settle(broke) :- catch(( zigurat_rollback, zigurat_auto_commit(false) ), _, true).

%% httpd_answered(+Options, +Request, +Extra, -Out) is det.
%% The bytes that answer Request, its writes committed.
%%
%% TWO REQUESTS THAT TAKE ONE FACT, AND THE SECOND IS MADE AGAIN (4.3.0). A page
%% that adds one to a count goes by the count it read; where another request's
%% page has changed it since, nothing of this one can be committed (the ball is
%% permission_error(commit, predicate, count/1)). It is rolled back and the page
%% runs again, on what is there now, as often as again(N) says. GET AND HEAD ARE
%% RUN AGAIN WITHOUT BEING TOLD TO, three times: whoever stands between a visitor
%% and this server may send them twice as it is. Any other method's page may have
%% done what no rollback takes back -- library(outbox) is for that -- and is
%% answered 503 unless again(N) is given, for the visitor to ask again. What the
%% page committed for itself (zigurat_commit/0) no rollback takes back either:
%% a page that does so is to have again(0). Through
%% 4.2.1 both were answered 200, and the count was one short, or was two counts.
%%
%% NOT IN A GREEN POOL, where each thing a page wrote before is committed
%% already: it is run once. (Nor does a request there set a global: that is a
%% write of the world's one store, and stops every other request to make it.)
httpd_answered(Options, Request, Extra, Out) :-
    httpd_option(settled(no), Options, yes),
    !,
    httpd_answer(Options, Request, Extra, Out).
httpd_answered(Options, Request, Extra, Out) :-
    httpd_agains(Options, Request, T),
    httpd_answered(T, Options, Request, Extra, Out).

httpd_answered(T, Options, Request, Extra, Out) :-
    httpd_answer(Options, Request, Extra, Out0),
    httpd_commit(Kept),
    (   T > 0,
        Kept = refused(E),
        httpd_lost(E)
    ->  T1 is T - 1,
        httpd_answered(T1, Options, Request, Extra, Out)
    ;   httpd_kept(Kept, Request, Extra, Out0, Out)
    ).

httpd_agains(Options, _, T) :-
    memberchk(again(T), Options),
    !.
httpd_agains(_, request(Method, _, _, _, _, _), 3) :-
    httpd_reads(Method),
    !.
httpd_agains(_, _, 0).

%% whether Ball says that another session was first
httpd_lost(Ball) :-
    nonvar(Ball),
    Ball = error(Formal, _),
    nonvar(Formal),
    Formal = permission_error(commit, predicate, _).

%% A REQUEST IS COMMITTED BEFORE IT IS ANSWERED (4.2.0), in a pool's worker as
%% in the single-threaded loop: the reply says that what it wrote is kept, so
%% it is asked for first, and one the store will not keep -- its disk is full,
%% its standby is not there -- is a 503, rolled back, with a line on stderr.
%% Through 4.1.1 the page's 200 was on its way before anybody asked, the
%% refusal was dropped, and an order that was in no store had been confirmed.
%% Not in a green pool, whose tasks commit each write as they make it.
httpd_kept(true, _, _, Out, Out) :-
    nb_setval('$httpd_kept', true).
httpd_kept(refused(E), Request, Extra, _, Out) :-
    nb_setval('$httpd_kept', false),
    httpd_refused(E),
    httpd_response(Request, 503, Extra, 'the server could not keep what this request wrote', Out).

%% true, or refused(Ball) for a commit that was; and true where there is no
%% transaction to commit, under --local and --http
httpd_commit(Kept) :-
    catch(zigurat_commit, E, true),
    (   var(E)
    ->  Kept = true
    ;   catch(zigurat_transaction_id(_), _, fail)
    ->  catch(zigurat_rollback, _, true),
        Kept = refused(E)
    ;   Kept = true
    ),
    catch(zigurat_auto_commit(false), _, true).

%% every refusal that nothing is made again for has its line
httpd_refused(E) :-
    (   nonvar(E), E = error(cocolog_error(Why), _) -> true ; Why = E ),
    catch(format(user_error, "httpd: a request's writes were refused and rolled back: ~w~n", [Why]), _, true).

httpd_loop(_, _, 0) :- !.
httpd_loop(S, Options, N) :-
    httpd_option(accept_timeout(AT), Options, 3600000),
    %% ACCEPT FAILING ENDS THE LOOP rather than spinning on it. A timeout
    %% and a closed listener look the same here, and retrying either one in
    %% a tight loop is how a server burns a core saying nothing.
    httpd_sock_accept(S, AT, C, _Peer),
    !,
    %% ONE CONNECTION MUST NOT TAKE THE SERVER WITH IT. A malformed request,
    %% a client that vanished, a page that threw -- each ends this
    %% conversation and nothing more, and the socket closes either way.
    (   catch(httpd_transact(C, Options), _, fail)
    ->  Out = ok
    ;   Out = broke
    ),
    httpd_sock_close(C),
    %% THE SAME RULE ON THE SINGLE-THREADED PATH, and it was missing here
    %% too: this loop is one goal as well, so a page's write waited for
    %% the whole server to stop.
    httpd_settle(Out),
    (   N < 0
    ->  N1 = N
    ;   N1 is N - 1
    ),
    httpd_loop(S, Options, N1).
httpd_loop(_, _, _).

httpd_transact(C, Options) :-
    httpd_option(max_request(MR), Options, 65536),
    httpd_option(read_timeout(RT), Options, 5000),
    httpd_conversation(C, Options, MR, RT, [], 1).

%% ---- one connection, one or more requests -----------------------------

%% A PERSISTENT CONNECTION IS A LOOP, not a special case bolted on. The
%% state carried round is the bytes that arrived and were NOT this request
%% -- the beginning of the next one, if the client pipelined -- and the
%% count, which is what max_keep_alive bounds.
httpd_conversation(C, Options, MR, RT, Buffered, N) :-
    (   httpd_read_request(C, MR, RT, Buffered, Request, Rest)
    ->  httpd_keep(Options, Request, N, Keep),
        httpd_connection_header(Keep, Extra),
        %% WHO IS ON THE CONNECTION, ADDED HERE and nowhere else. The
        %% client's own `Tls-Peer-*' headers are stripped on BOTH
        %% transports and the real ones put on only when a handshake
        %% settled them -- so `httpd_answer/3' is still a request in and
        %% bytes out, and every routing rule below it is unchanged.
        httpd_identify(C, Request, Identified),
        (   ws_upgrade_asked(Identified)
        ->  %% A HANDSHAKE IS ROUTED LIKE ANY REQUEST, AND ONCE. A page that
            %% answers `websocket(Goal)' gets the connection; any other
            %% answer is sent as it would be, and either way this is the
            %% last thing said on it as HTTP.
            httpd_route(Options, Identified, Reply),
            httpd_upgrade(C, Options, Identified, Rest, Reply)
        ;   httpd_answered(Options, Identified, Extra, Out),
            httpd_sock_write(C, Out),
            (   Keep == keep
            ->  httpd_option(keep_alive_timeout(KT), Options, 2000),
                N1 is N + 1,
                httpd_conversation(C, Options, MR, KT, Rest, N1)
            ;   true
            )
        )
    ;   %% NOTHING PARSEABLE, and what that means depends on where we are.
        %% On the FIRST request the client sent rubbish, or nothing, and 400
        %% is the answer. On a LATER one it simply went away -- an idle
        %% keep-alive connection ending is the normal end of a conversation,
        %% not an error, and writing 400 into a socket nobody is reading is
        %% noise in the log at both ends.
        (   N =:= 1
        ->  http_response(400, ['Connection'-close], 'bad request', Out),
            httpd_sock_write(C, Out)
        ;   true
        )
    ).

%% READ UNTIL IT PARSES, because one tcp_read is not a request. A POST
%% larger than a segment arrives in pieces, and library(http) fails on a
%% body shorter than its Content-Length -- which is the signal to read
%% again, not to answer 400. It terminates because tcp_read FAILS at end of
%% input and on timeout, and because the accumulated length is checked
%% against the ceiling every round: a client that sends for ever is cut off
%% by max_request rather than believed.
%%
%% THE BUFFER IS TRIED BEFORE THE SOCKET, which is what makes pipelining
%% work and is not merely an optimisation: a second request that arrived in
%% the same segment as the first is already in hand, and going back to
%% tcp_read for it would block until the idle timeout and then answer a
%% request the client sent long ago.
httpd_read_request(C, MR, RT, Acc, Request, Rest) :-
    (   http_request(Acc, Request, Rest)
    ->  true
    ;   httpd_sock_read(C, MR, RT, Chunk),
        append(Acc, Chunk, All),
        length(All, N),
        N =< MR,
        httpd_read_request(C, MR, RT, All, Request, Rest)
    ).

%% RFC 7230 section 6.3, both halves of it: HTTP/1.1 persists unless the
%% client says `Connection: close', and HTTP/1.0 closes unless it says
%% `Connection: keep-alive'. Getting the 1.0 half wrong is the version that
%% hangs an old client, which waits for an end-of-body that never comes
%% because the server is waiting for a request it will never send.
httpd_keep(Options, Request, N, Keep) :-
    httpd_option(keep_alive(KA), Options, true),
    httpd_option(max_keep_alive(Max), Options, 100),
    Request = request(_, _, _, Version, _, _),
    (   KA \== true                     -> Keep = close
    ;   N >= Max                        -> Keep = close
    ;   httpd_connection_is(Request, close) -> Keep = close
    ;   Version = http(1, 1)            -> Keep = keep
    ;   httpd_connection_is(Request, 'keep-alive') -> Keep = keep
    ;   Keep = close
    ).

%% The header is a COMMA-SEPARATED LIST of tokens -- `keep-alive, Upgrade'
%% is ordinary -- so this looks for the token inside the value rather than
%% testing the whole of it. `close' is not a substring of `keep-alive', and
%% a value naming both means close, which the caller's order gives it.
httpd_connection_is(Request, Token) :-
    http_header(Request, 'Connection', V),
    downcase_atom(V, D),
    sub_atom(D, _, _, _, Token).

%% ---- a page that speaks websocket ---------------------------------------
%%
%% THE SESSION RUNS ON THIS CONNECTION, in this conversation's turn: the
%% single-threaded loop is held for as long as it lasts, and a worker of
%% `concurrency(thread(N))' and `concurrency(green(N))' are -- so a server
%% with sessions that last wants a pool.
%% Nothing fences a session the way page_limit fences a page: a session is
%% long by nature, and it ends when its goal returns.
%%
%% AND IT IS ONE TRANSACTION, as a connection always is here: what a
%% session writes is committed when it ends. A session that wants its
%% writes seen sooner commits them itself (zigurat_commit/0).
%% A page that answers such a request with an ordinary reply is run once, as
%% one that takes the connection is
httpd_upgrade(C, Options, Request, Rest, websocket(Goal)) :- !,
    httpd_session(Options),
    ws_accept(C, Request, Rest, Goal, []).
httpd_upgrade(C, Options, Request, Rest, websocket(Goal, WOptions)) :- !,
    httpd_session(Options),
    ws_accept(C, Request, Rest, Goal, WOptions).
httpd_upgrade(C, Options, Request, _, Reply) :-
    httpd_plain_reply(Reply, reply(S, Hs, Body)),
    http_response(S, ['Connection'-close|Hs], Body, Out0),
    (   httpd_option(settled(no), Options, yes)
    ->  Out = Out0
    ;   httpd_commit(Kept),
        httpd_kept(Kept, Request, ['Connection'-close], Out0, Out)
    ),
    httpd_sock_write(C, Out).

%% what the session writes is to be settled when it ends
httpd_session(Options) :-
    (   httpd_option(settled(no), Options, yes)
    ->  true
    ;   nb_setval('$httpd_kept', true)
    ).

%% A websocket answer to a request that did not ask to upgrade is 426, the
%% status that says which protocol the path wants -- and not a failure the
%% loop would read as a broken request.
httpd_plain_reply(reply(S, Hs, Body), reply(S, Hs, Body)) :- !.
httpd_plain_reply(websocket(_), R) :- !, httpd_websocket_only(R).
httpd_plain_reply(websocket(_, _), R) :- httpd_websocket_only(R).

httpd_websocket_only(reply(426, ['Upgrade'-websocket, 'Sec-WebSocket-Version'-'13'],
                           'this path speaks websocket')).

%% SAID EXPLICITLY IN BOTH DIRECTIONS. `Connection: close' is the only
%% warning a client gets that this is the last response on the socket, and
%% while `keep-alive' is the HTTP/1.1 default and needs no announcing, an
%% HTTP/1.0 client will not persist without hearing it.
httpd_connection_header(close, ['Connection'-close]).
httpd_connection_header(keep,  ['Connection'-'keep-alive']).

%% ---- a request in, bytes out ------------------------------------------

%% httpd_answer(+Options, +Request, -Codes) is semidet.
%% The whole server, minus the socket. Every routing rule below is reachable
%% from here with no listener and no client, which is how test/httpd.sh
%% checks the path rules without opening a port.

httpd_answer(Options, Request, Codes) :-
    httpd_answer(Options, Request, [], Codes).

%% httpd_answer(+Options, +Request, +Extra, -Codes) is semidet.
%% Extra rides in FRONT of whatever the route decided, so the connection
%% loop can say `Connection: close' without the router knowing a connection
%% exists. Everything above this line is still a request in and bytes out.
httpd_answer(Options, request(head, P, Q, V, H, B), Extra, Codes) :-
    !,
    httpd_route(Options, request(get, P, Q, V, H, B), Reply),
    httpd_plain_reply(Reply, reply(S, Hs, Body)),
    append(Extra, Hs, All),
    httpd_response(request(head, P, Q, V, H, B), S, All, Body, Codes).
httpd_answer(Options, Request, Extra, Codes) :-
    httpd_route(Options, Request, Reply),
    httpd_plain_reply(Reply, reply(S, Hs, Body)),
    append(Extra, Hs, All),
    http_response(S, All, Body, Codes).

%% httpd_response(+Request, +Status, +Headers, +Body, -Codes) is det.
%% The bytes that answer Request -- unbound for one that could not be read.
%%
%% HEAD IS GET WITH THE BODY REMOVED, and removed at the END -- after
%% Content-Length has been computed from the real body -- so the headers
%% are byte for byte the ones GET would have sent. The split is arithmetic
%% rather than a search for the blank line: http_response/4 appends the
%% body last, so the head is everything but the final |Body| codes, and a
%% body that happens to contain CRLFCRLF cannot confuse it.
%%
%% EVERY REPLY THAT TAKES A PAGE'S PLACE COMES HERE TOO (4.2.1): through 4.2.0
%% a HEAD whose commit was refused was answered with the 503's body, which a
%% client on a connection kept alive reads as the start of the next answer.
httpd_response(Request, S, Hs, Body, Codes) :-
    nonvar(Request),
    Request = request(head, _, _, _, _, _),
    !,
    http_response(S, Hs, Body, Full),
    http_body_codes(Body, BC),
    length(BC, BL),
    length(Full, T),
    HL is T - BL,
    length(Codes, HL),
    append(Codes, _, Full).
httpd_response(_, S, Hs, Body, Codes) :-
    http_response(S, Hs, Body, Codes).

%% ---- routing ----------------------------------------------------------

%% A PAGE GETS FIRST REFUSAL, then the static half. That order is what
%% every server does and the only one that lets a page shadow a file.
%%
%% The catch is what separates "not mine" from "mine and broken": a page
%% that fails leaves Reply unbound and this clause fails, so the static
%% clause runs; a page that throws is answered 500 here and the static
%% clause never sees it.
%% AND IT RUNS UNDER A CEILING. A page is a program somebody wrote, and one
%% that loops would otherwise take the whole server with it -- this listens
%% on one connection at a time, so a wedged page is not a slow request, it
%% is the end of the service. call_limited/3 spends at most page_limit
%% inferences and then stops, and the request that did it gets the 500.
%%
%% WHAT THE CEILING DOES NOT UNDO: a page that ASSERTED before it looped has
%% asserted. Bindings are on the trail and come back; the store does not
%% shrink, which is the property `assert' itself relies on. A page that
%% writes should do it last, or not care.
httpd_route(Options, Request, Reply) :-
    httpd_option(pages(Pages), Options, true),
    Pages == true,
    httpd_option(page_limit(Limit), Options, 1000000),
    Request = request(_, Path, _, _, _, _),
    catch(call_limited(httpd_page(Path, Request, R), Limit, Spent),
          Ball,
          ( (   httpd_lost(Ball)
            ->  R = reply(503, [], 'another request was first'),
                ( httpd_option(settled(no), Options, yes) -> httpd_refused(Ball) ; true )
            ;   R = reply(500, [], 'page raised')
            ),
            Spent = true )),
    !,
    (   Spent == inference_limit_exceeded
    ->  Reply = reply(500, [], 'page exceeded its inference limit')
    ;   Reply = R
    ).
httpd_route(Options, Request, Reply) :-
    httpd_static(Options, Request, Reply).

%% THE PREDICATE MUST EXIST even when no page has been loaded, or calling it
%% raises an existence error and the catch above turns "no pages here" into
%% a 500 for every request. A clause that fails costs one inference and says
%% the right thing.
httpd_page(_, _, _) :- fail.

%% ---- static files -----------------------------------------------------

%% NO ROOT MEANS NO FILES. Not "the working directory", which is what a
%% default of '.' would mean -- and the working directory of a server is
%% whatever the shell that started it happened to be in.
httpd_static(Options, Request, Reply) :-
    httpd_option(root(Root), Options, ''),
    (   Root == ''
    ->  Reply = reply(404, [], 'not found')
    ;   httpd_static_(Root, Options, Request, Reply)
    ).

httpd_static_(Root, Options, request(Method, Path, _, _, _, _), Reply) :-
    (   \+ httpd_safe_path(Path, _)
    ->  Reply = reply(400, [], 'bad path')
    ;   \+ httpd_reads(Method)
    ->  Reply = reply(405, ['Allow'-'GET, HEAD'], 'method not allowed')
    ;   httpd_safe_path(Path, Segs),
        httpd_resolve(Root, Segs, Options, File),
        httpd_file(File, Options, Reply)
    ).

%% GET and HEAD only. A static file has nothing to say to a POST, and 405
%% with an Allow header is the answer that tells a client so.
httpd_reads(get).
httpd_reads(head).

httpd_file(File, Options, Reply) :-
    (   httpd_is_page_source(File)
    ->  %% THE SOURCE-DISCLOSURE RULE, and the reason it is here rather than
        %% in the extension table: reaching this clause means NO page
        %% claimed the path, so the only way to serve it would be as text --
        %% which is to say, to hand out the program.
        Reply = reply(404, [], 'not found')
    ;   \+ exists_file(File)
    ->  Reply = reply(404, [], 'not found')
    ;   httpd_option(max_file(Max), Options, 1048576),
        size_file(File, Size),
        Size > Max
    ->  Reply = reply(413, [], 'file too large')
    ;   read_file_to_codes(File, Codes)
    ->  httpd_type(File, Type),
        Reply = reply(200, ['Content-Type'-Type], Codes)
    ;   %% It existed a moment ago and will not read now: a permission, a
        %% race with a writer, a device. 500 rather than 404, because 404
        %% would say it is not there and it is.
        Reply = reply(500, [], 'cannot read')
    ).

httpd_is_page_source(File) :- file_name_extension(_, pl, File).

%% ---- the path rule ----------------------------------------------------

%% httpd_safe_path(+Path, -Segments) is semidet.
%% Fails on anything that is not a path this server will resolve, and that
%% failure is a 400. Path arrives PERCENT-DECODED from library(http).
httpd_safe_path(Path, Segs) :-
    atom(Path),
    atom_codes(Path, Cs),
    %% A NUL ENDS A C STRING, and this check CANNOT FIRE TODAY -- said
    %% plainly rather than left to look like a working defence. An atom in
    %% cocolog is a C string, so library(http) truncated the target at the
    %% NUL before it ever built the atom: `/a.txt\0/../../etc/passwd' IS
    %% the atom `/a.txt' by the time it arrives here, and there is nothing
    %% left to reject.
    %%
    %% That truncation is safe in the only direction that matters, which is
    %% why this is a guard and not a repair: it can only make a path
    %% SHORTER, and a prefix of a contained path is still contained. The
    %% attack it defeats elsewhere -- appending an escape past a check --
    %% needs the tail to survive, and here it does not.
    %%
    %% The line stays because the guard is one inference and the day
    %% cocolog grows a byte-safe atom is the day it starts mattering.
    %% test/httpd.sh checks the truncation itself, not this clause.
    \+ memberchk(0, Cs),
    atomic_list_concat(Raw, '/', Path),
    %% An origin-form request target is absolute, so the split's first piece
    %% is the empty atom before the leading slash. Anything else is not a
    %% path we were asked for.
    Raw = ['' | Rest],
    httpd_segments(Rest, [], Segs).

httpd_segments([], Acc, Segs) :- reverse(Acc, Segs).
%% `//' collapses, and so does a trailing slash -- both leave an empty piece
httpd_segments([''|T], Acc, Segs) :- !, httpd_segments(T, Acc, Segs).
httpd_segments(['.'|T], Acc, Segs) :- !, httpd_segments(T, Acc, Segs).
%% THE CUT IS BEFORE THE POP ON PURPOSE. With nothing to pop, this fails the
%% whole predicate -- a 400 -- instead of falling to the last clause and
%% treating `..' as the NAME of a directory to look up.
httpd_segments(['..'|T], Acc, Segs) :- !, Acc = [_|Rest], httpd_segments(T, Rest, Segs).
httpd_segments([S|T], Acc, Segs) :- httpd_segments(T, [S|Acc], Segs).

%% A directory answers with its index file. Checked after joining rather
%% than by looking for a trailing slash, because `/docs' and `/docs/' name
%% the same directory and only one of them says so.
httpd_resolve(Root, Segs, Options, File) :-
    atomic_list_concat([Root|Segs], '/', Joined),
    (   exists_directory(Joined)
    ->  httpd_option(index(Ix), Options, 'index.html'),
        atomic_list_concat([Joined, Ix], '/', File)
    ;   File = Joined
    ).

%% ---- content types ----------------------------------------------------

httpd_type(File, Type) :-
    file_name_extension(_, Ext, File),
    (   httpd_content_type(Ext, T)
    ->  Type = T
    ;   Type = 'application/octet-stream'
    ).

%% A CHARSET ON EVERY TEXT TYPE. Without one a browser guesses, and a
%% guessed encoding on attacker-controlled bytes has been a cross-site
%% scripting vector for as long as there have been browsers.
httpd_content_type(html, 'text/html; charset=utf-8').
httpd_content_type(htm,  'text/html; charset=utf-8').
httpd_content_type(txt,  'text/plain; charset=utf-8').
httpd_content_type(md,   'text/plain; charset=utf-8').
httpd_content_type(css,  'text/css; charset=utf-8').
httpd_content_type(js,   'text/javascript; charset=utf-8').
httpd_content_type(json, 'application/json').
httpd_content_type(xml,  'application/xml').
httpd_content_type(csv,  'text/csv; charset=utf-8').
httpd_content_type(png,  'image/png').
httpd_content_type(jpg,  'image/jpeg').
httpd_content_type(jpeg, 'image/jpeg').
httpd_content_type(gif,  'image/gif').
httpd_content_type(svg,  'image/svg+xml').
httpd_content_type(ico,  'image/x-icon').
httpd_content_type(webp, 'image/webp').
httpd_content_type(pdf,  'application/pdf').
httpd_content_type(wasm, 'application/wasm').
httpd_content_type(gz,   'application/gzip').
httpd_content_type(zip,  'application/zip').

%% ---- options ----------------------------------------------------------

%% httpd_option(+Template, +Options, +Default) is det.
%% Template is the option with its argument UNBOUND -- `index(Ix)' -- so
%% memberchk binds it from the list, and `arg/3' binds it from the default
%% when the list has nothing to say. Called with a bound argument it would
%% test rather than fetch, which is not what any caller here wants.
httpd_option(Template, Options, Default) :-
    (   memberchk(Template, Options)
    ->  true
    ;   arg(1, Template, Default)
    ).

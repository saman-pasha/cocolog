%% LIBRARY 16 -- library(httpd): a server whose pages are clauses
%%
%%     ./cocolog run tutorials/library/16-httpd.pl main
%%
%% TIER 2: `use_module(library(httpd))', which pulls in library(tcp),
%% library(http) and library(thread). Clauses only -- the sockets are
%% tcp's C and the parse is http's grammar; routing, path safety, content
%% types, keep-alive and the loop are all here, in Prolog.
%%
%% THIS FILE DOES NOT START A SERVER. It shows you the pieces, checks the
%% ones that can be checked without a socket, and tells you how to run
%% one. Starting a listener inside a tutorial that the suite runs would
%% mean a port, a race and a cleanup, and none of that teaches anything.
%%
%% THE POINT IS THE LAST WORD OF THE TITLE. Zeytun serves a knowledge base
%% over HTTP and answers with rows. This answers with whatever a CLAUSE
%% can compute, in the same process that holds the store -- so a page sees
%% the knowledge base directly, with no protocol in between.
%%
%% ---- A PAGE ----------------------------------------------------------
%%
%%     httpd_page('/hello', _Request, reply(200, [], 'hi')).
%%
%%     httpd_page('/who', request(_,_,Query,_,_,_), reply(200, [], Answer)) :-
%%         memberchk(name-N, Query),
%%         atom_concat('hello ', N, Answer).
%%
%% A page that FAILS is a 404 -- it did not claim the path, so the static
%% half gets its turn. One that THROWS is a 500 and does not fall
%% through, because an error is a page saying "this is mine and it broke".
%% One that LOOPS is a 500 too, after `page_limit' inferences.
%%
%% ---- LOAD PAGES WITH `use_module', NEVER A CONSULT -------------------
%%
%% It matters in every arrangement but --local: a module's clauses are
%% MUTED, so they belong to this process and are never written through to
%% the shared knowledge base. A page consulted instead would be saved into
%% the database and listed as somebody's own program.
%%
%% AND IN THREAD MODE (`concurrency(thread(N))', the older `workers(N)')
%% IT IS THE ONLY THING THAT WORKS, with a silent 404 as the failure. A
%% thread worker answers each request as an ISOLATED PROOF -- fresh
%% machine, fresh store -- and a fresh store is filled from the
%% process-wide MODULE REGISTRY, which `use_module' writes and a consult
%% does not. GREEN MODE (`concurrency(green(N))') has no such rule: its
%% tasks run over the parent's ONE store, so a consulted page answers
%% there as it does with no pool at all.

:- use_module(library(httpd)).

%% THE THREE MODES, in a predicate of their own: main/0 must fit one page
%% (cocolint Z1), and this block is what pushed it over.
concurrency_modes :-
    format("-- THREE CONCURRENCY MODES, one name: concurrency(Mode)~n"),
    format("~n"),
    format("     concurrency(none)        this thread answers, one at a time~n"),
    format("                              (the default)~n"),
    format("     concurrency(thread(N))   N OS threads, an ISOLATED proof a~n"),
    format("                              request: fresh machine and store,~n"),
    format("                              one transaction, pages must be~n"),
    format("                              MODULES~n"),
    format("     concurrency(green(N))    N green tasks over library(async),~n"),
    format("                              over the ONE store the world shares~n"),
    format("~n"),
    format("   Bare `thread' and `green' take one worker a core. workers(N)~n"),
    format("   is the older spelling of thread(N) (workers(0) is none).~n"),
    format("~n"),
    format("   GREEN MODE IS THE SHARED STORE'S, in what it gives and what~n"),
    format("   it costs: a consulted page answers (no module-registry rule),~n"),
    format("   and a request is NOT a transaction -- a write lands as the~n"),
    format("   page makes it, and a page that throws after writing leaves~n"),
    format("   the write. Its acceptor POLLS (accept_poll, 2 ms by default):~n"),
    format("   it holds its worker while it waits, and a task pinned there~n"),
    format("   runs only when it yields. A store write takes the world's~n"),
    format("   barrier, but an accept, a read and the other socket waits~n"),
    format("   are declared foreign calls, which a write does not wait for~n"),
    format("   (since 3.64.4: through 3.64.3 a request's FIRST compile of~n"),
    format("   each clause waited for the acceptor's poll). A request that~n"),
    format("   writes still waits for a worker held in a call that is not;~n"),
    format("   thread mode has no such coupling, which is why a write-heavy~n"),
    format("   server wants it.~n").

%% Pages, as clauses. In a real program these live in their own file and
%% are loaded with use_module -- see the note above.
httpd_page('/hello', _, reply(200, [], 'hello, world')).

httpd_page('/greet', request(_, _, Query, _, _, _), reply(200, [], Body)) :-
    memberchk(name-Name, Query),
    atom_concat('hello ', Name, Body).

httpd_page('/boom', _, _) :- throw(error(demo_failure, '/boom')).

main :-
    format("~n-- a page is a clause, and answering one is calling it~n"),
    httpd_page('/hello', request(get, '/hello', [], http(1,1), [], []), R1),
    must('the /hello page', R1, reply(200, [], 'hello, world')),

    format("~n-- ...and the request is a TERM, so the query is just a list~n"),
    Req = request(get, '/greet', [name-ada], http(1,1), [], []),
    httpd_page('/greet', Req, reply(_, _, Body)),
    must('/greet?name=ada', Body, 'hello ada'),

    format("~n-- a page that does not claim the path simply FAILS~n"),
    ( httpd_page('/nothing', request(get, '/nothing', [], http(1,1), [], []), _)
    -> P = answered ; P = failed ),
    must('an unclaimed path', P, failed),
    format("   ...which is what makes it a 404: the static half gets its~n"),
    format("   turn, and only then is it really not there.~n"),

    format("~n-- and one that throws is a 500, not a 404~n"),
    ( catch(httpd_page('/boom', request(get, '/boom', [], http(1,1), [], []), _),
            error(demo_failure, _), true)
    -> T = threw ; T = quiet ),
    must('/boom', T, threw),
    format("   An error is a page saying `this is mine and it broke'.~n"),
    format("   Falling through to the static half there would serve a~n"),
    format("   404 for a bug, which is the wrong answer twice.~n"),

    format("~n-- path safety is a predicate, and it is worth reading~n"),
    checks_safe('/a/b', safe),
    checks_safe('/../etc/passwd', refused),
    checks_safe('/a/../../b', refused),

    format("~n-- content types come from the extension~n"),
    %% TWO PREDICATES, and the split is worth noticing. The TABLE is keyed
    %% on the bare extension; `httpd_type/2' is the one that takes a file
    %% name, pulls the extension off it and falls back when the table has
    %% nothing. A table you can read at a glance, and one place that
    %% decides what "unknown" means.
    httpd_content_type(html, CT1),
    must('the table, keyed on the extension', CT1, 'text/html; charset=utf-8'),
    httpd_type('index.html', T1), must('httpd_type/2 on a file name', T1, CT1),
    httpd_type('a.css', T2), must('css', T2, 'text/css; charset=utf-8'),
    httpd_type('a.json', T3), must('json', T3, 'application/json'),
    httpd_type('a.unknown', T4),
    must('and anything the table has not got', T4, 'application/octet-stream'),
    format("   `charset=utf-8' on the text types is deliberate: a browser~n"),
    format("   that has to guess an encoding guesses wrong eventually,~n"),
    format("   and everything this library writes is UTF-8 bytes.~n"),

    format("~n-- HOW TO ACTUALLY RUN ONE~n"),
    format("~n"),
    format("     %% pages.pl~n"),
    format("     httpd_page('/hello', _, reply(200, [], 'hi')).~n"),
    format("~n"),
    format("     %% server.pl~n"),
    format("     :- use_module(library(httpd)).~n"),
    format("     :- use_module('pages.pl').        %% a MODULE, not a consult~n"),
    format("     main :- httpd_serve(8080, [root('./public'), concurrency(thread(4))]).~n"),
    format("~n"),
    format("     $ ./cocolog run server.pl main~n"),
    format("~n"),
    format("   THE OPTIONS worth knowing: root(Dir) serves static files~n"),
    format("   under it; page_limit(N) is how many inferences ONE page may~n"),
    format("   spend before it is a 500, which is what keeps a looping page~n"),
    format("   from ending the service; keep_alive(Bool) and~n"),
    format("   max_keep_alive(N) bound a persistent connection.~n"),
    format("~n"),
    concurrency_modes,

    format("~n-- OR ON A SOCKET FILE: unix(Path) where the port stands~n"),
    format("~n"),
    format("     main :- httpd_serve(unix('/run/app/http.sock'), [concurrency(thread(4))]).~n"),
    format("~n"),
    format("   behind nginx's  proxy_pass http://unix:/run/app/http.sock;~n"),
    format("   or for  curl --unix-socket /run/app/http.sock http://localhost/~n"),
    format("   -- and nothing above the transport knows. library(tcp) makes~n"),
    format("   the file, replaces one a dead server left behind, never takes~n"),
    format("   a live one's, and removes it when the server stops (lesson 17).~n"),
    format("   Who may connect is the file's permissions, so tls(...) is~n"),
    format("   refused there, before anything listens:~n"),
    ( catch(httpd_serve(unix('/nonexistent/http.sock'), [tls([])], 1), error(E, _), true)
    -> true ; E = none ),
    must('tls(...) on a socket file', E, domain_error(tcp_port, unix('/nonexistent/http.sock'))),

    format("~n-- AND EACH REQUEST IS ITS OWN TURN, under the THREAD pool~n"),
    format("   A worker's goal runs for the life of the server and a~n"),
    format("   store CACHES, so two workers answering writes would hold~n"),
    format("   two pictures of the same predicate, and neither would see~n"),
    format("   what the other's visitors wrote. (Through 4.2.1 the second~n"),
    format("   commit overwrote the first: three POSTs, one after another,~n"),
    format("   left TWO facts.) So a THREAD worker runs each request~n"),
    format("   isolated: fresh machine, fresh store, fresh connection, one~n"),
    format("   commit. Green mode shares one store by design and gives that~n"),
    format("   up; the price is stated above.~n~n"),
    format("~n-- HTTPS IS ONE OPTION, and only the transport changes~n"),
    format("~n"),
    format("     httpd_serve(9443, [ tls([ certificate('node.crt'),~n"),
    format("                               key('node.key'),~n"),
    format("                               authority('ca.crt') ]),~n"),
    format("                         concurrency(thread(4)) ]).~n"),
    format("~n"),
    format("   A connection became a TAGGED TERM -- plain(S) or~n"),
    format("   secure(S) -- and five predicates dispatch on it. Routing,~n"),
    format("   keep-alive, the path rules and httpd_answer/3 are the~n"),
    format("   same code on both, so HTTPS cannot drift away from HTTP~n"),
    format("   by being maintained separately.~n"),
    format("~n"),
    format("   AND A PAGE KNOWS WHO IS ON THE CONNECTION. The handshake~n"),
    format("   settled it against the authority before a byte moved, and~n"),
    format("   it arrives as two headers a page reads like any other:~n"),
    format("~n"),
    format("     httpd_page('/ledger', Req, reply(200, [], done)) :-~n"),
    format("         http_header(Req, 'Tls-Peer-Permissions', G),~n"),
    format("         atomic_list_concat(Gs, ',', G),~n"),
    format("         member(One, Gs), ca_covers(One, 'ledger.write').~n"),
    format("~n"),
    format("   THE CLIENT'S OWN Tls-Peer-* HEADERS ARE STRIPPED FIRST,~n"),
    format("   on both transports. A client may send any header it~n"),
    format("   likes, and a server that merely ADDED its own would~n"),
    format("   leave two -- with the client's first, which is the one~n"),
    format("   http_header/3 finds. That is the standard reverse-proxy~n"),
    format("   hole. On a PLAIN connection they are stripped and not~n"),
    format("   replaced, so a page that trusts them is closed to port 80~n"),
    format("   by construction.~n~n"),
        format("done~n").

checks_safe(Path, Want) :-
    ( httpd_safe_path(Path, _) -> Got = safe ; Got = refused ),
    must(Path, Got, Want).

%% ---- the two helpers every lesson here carries ------------------------
%% REPEATED ON PURPOSE, in every file. A tutorial you can copy anywhere and
%% run is worth six duplicated lines; a tutorial that needs a support
%% library beside it is a tutorial that stops working the moment it is
%% moved.
show(Label, Value) :- format("   ~w = ~q~n", [Label, Value]).

%% `must/3' IS WHY THESE FILES ARE TESTS. Every claim a lesson makes is a
%% goal that has to hold: get it wrong and `main' FAILS, loudly, naming
%% both answers. A tutorial that prints whatever it computed is a tutorial
%% that goes quietly wrong the day the language changes underneath it.
must(Label, Got, Want) :-
    (   Got == Want
    ->  format("   ~w = ~q~n", [Label, Got])
    ;   format("   ~w = ~q  BUT THIS LESSON SAYS ~q~n", [Label, Got, Want]),
        fail
    ).

/* zigurat.h -- a Zigurat client for C, with no C++ in it.
 *
 * WHY THIS EXISTS. Connector/ is the client, and it is C++: std::string in the
 * signatures, templates over the Type classes, exceptions for errors. A C
 * program cannot call it, and a C program that wants to would have to link the
 * C++ runtime and wrap every entry point. This is the same protocol spoken
 * straight from C: one .h, one .c, libc and the sockets API and nothing else.
 *
 * It was written for cocolog -- a Prolog interpreter that keeps its knowledge
 * base in Zigurat and is compiled from Cicili to C -- but there is nothing
 * about it that is specific to that.
 *
 * WHAT IT IS NOT. It does not do TLS. Connector/ does, through this project's
 * own TLS implementation, which is C++; a C client that needed an encrypted
 * connection would have to bring one. Use this inside a trust boundary, or put
 * a tunnel in front of it.
 *
 * ERRORS ARE RETURN CODES, not exceptions: every call answers 1 for success
 * and 0 for failure, and zg_error() then says what went wrong.
 *
 * A failure that the SERVER reported -- a suite that will not compile, a
 * procedure that threw -- leaves the connection in step and usable: the
 * message is read off the wire as part of reporting it. A failure in the
 * TRANSPORT does not, and neither does one this client raises after it has
 * started writing: the protocol is a stream, and a call that stopped half way
 * through has left bytes in it that the next call would read as its own. The
 * length limits below are therefore all checked BEFORE anything goes out, so
 * an over-long value is a failure you can carry on from.
 *
 * THE WIRE, for anyone maintaining this against the C++ side:
 *
 *   integers   native size, NETWORK byte order -- big-endian, including
 *              doubles. StreamIO has two stream families and the socket uses
 *              the reversing one: SocketIO/tcpstream.hpp is
 *              `class tcpstream : public nbostream'. (hbostream, which does
 *              NOT reorder, is for files and buffers -- reading that one by
 *              mistake costs an afternoon, because the symptom is a hang in a
 *              call that has a Text in it and nothing else looks wrong.)
 *   string     uint8 length, then that many bytes. 255 is the limit, and it is
 *              a hard one: the C++ side truncates the length to a byte rather
 *              than failing, so a longer value is silently cut.
 *   text       uint16 length, then the bytes. 65535, same caveat.
 *   field      a type-descriptor byte, then the value -- unless the high bit
 *              of that byte is set, which means NULL and no value follows.
 *
 * A CONVERSATION:
 *
 *   connect                       -> server sends a size_t transaction id
 *   write string "call"           -> server sends a result byte
 *   write string "demo::proc"     -> server sends a result byte
 *   write the IN parameters as fields
 *   read results until SUCCESSFUL_DONE
 *
 * Reading the results is not optional. What is left unread stays in the
 * stream, and the next call reads it instead of its own reply.
 */

#ifndef ZIGURAT_C_H
#define ZIGURAT_C_H

#include <stddef.h>

/* coco_tls_options, shared by both clients -- see client/tls.c. */
#include "zeytun.h"
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Matches Connector/resulttype.hpp. */
typedef enum {
  ZG_SUCCESSFUL_DONE   = 0,
  ZG_CURSOR_OPEN       = 1,
  ZG_CURSOR_FETCH      = 2,
  ZG_CURSOR_CLOSE      = 3,
  ZG_RETURN_VALUE      = 4,
  ZG_EXCEPTION_THROWN  = 5
} zg_result_t;

/* Matches MVCCS/isolationlevel.hpp. */
typedef enum {
  ZG_READ_UNCOMMITTED = 0,
  ZG_READ_COMMITTED   = 1,
  ZG_REPEATABLE_READ  = 2,
  ZG_SNAPSHOT         = 3,
  ZG_SERIALIZABLE     = 4
} zg_isolation_t;

/* What the WIRE can carry in one value. Longer than this and the C++ side
 * truncates the length rather than complaining, so this client refuses
 * instead: a silently shortened knowledge base is worse than a failed call.
 *
 * WHAT A COLUMN WILL HOLD IS SMALLER, and the protocol does not know it. A row
 * has to fit in a page: MEMORY/PAGE_SIZE is 65536 by default since ZiguratIP
 * 1.0.0 (and cocolog 1.10.0's embedded store), and a store made before then
 * is on 8192, where a Text of 8000 stores and one of 8192 comes back as
 * "allocation overflow". Anything putting large values in a table should
 * chunk them well under the page size rather than up to ZG_MAX_TEXT. */
#define ZG_MAX_STRING 255u
#define ZG_MAX_TEXT   65535u

typedef struct zg_conn zg_conn;

/* Connects and reads the transaction id the server opens with. Answers NULL on
 * failure; ERR, if given, is filled with the reason. TIMEOUT_SECONDS of 0
 * means no timeout. */
/* TLS FOR THE BINARY PROTOCOL, set once before `zg_open'. ZiguratIP's
 * `SERVER/TLS_MODE: TRUE' turns 2160 into a mutually authenticated port --
 * the same port, a different thing on it -- with `TLS_CLIENT_AUTH'
 * defaulting to REQUIRED, because the binary protocol has no anonymous
 * use. With `SECURITY/PERMISSIONS_MODE' on, the certificate that opened
 * the connection also decides which tables and procedures it reaches.
 *
 * PROCESS-WIDE, like the Zeytun client's: a cocolog reaches one server in
 * an arrangement chosen from argv before the first goal runs, and
 * `zg_reopen' needs it too -- a connection that was secure must come back
 * secure and has nowhere else to learn that. See client/zeytun.h for the
 * options themselves; they are the same struct.
 *
 * Not called at all means plaintext, which is what it was. */
void zg_tls_configure_flat(const char *cacert, const char *capath,
                           const char *cert, const char *key,
                           const char *key_pass, int insecure);

zg_conn *zg_open(const char *host, const char *service, int timeout_seconds,
                 char *err, size_t errcap);

/* Opens the knowledge base EMBEDDED: the same store, inside this process,
 * no server and no socket. `dir' is a directory the engine keeps its two
 * files in; it is created if missing. Everything else in this header then
 * works unchanged on the handle. Only a build that linked the embedded
 * engine (embed/embed.o, see embed/build.sh) can do this -- without it the
 * call fails with a message saying so.
 *
 * A HANDLE BELONGS TO THE THREAD THAT OPENED IT, and another may use it too:
 * that one has a transaction of its own, in the engine or down a socket of
 * its own, dialled at its first verb (4.3.0) and closed with the thread. */
zg_conn *zg_open_embed(const char *dir, char *err, size_t errcap);

void zg_close(zg_conn *c);
int  zg_is_open(const zg_conn *c);

/* Dials again down the SAME zg_conn, so every pointer to it stays valid.
 *
 * WHY THIS EXISTS AND zg_close/zg_open WOULD NOT DO. A server-side exception
 * ends the connection (see zg_result), and under concurrent access ZiguratIP
 * raises transient ones -- so a worker that means to keep going has to redial.
 * By then the connection has been handed to things that hold it: a coco_zg
 * knowledge-base backend keeps the pointer it was attached with. Closing and
 * opening would give a new pointer and leave every one of those dangling, so
 * this reuses the object and only replaces the socket underneath it.
 *
 * Answers 1, or 0 with the reason in zg_error. Whatever the old connection had
 * open -- its transaction included -- is gone either way: this is recovery,
 * not resumption. */
int zg_reopen(zg_conn *c, const char *host, const char *service,
              int timeout_seconds);

/* A rollback, or, where the server ended the connection by refusing a call
 * -- the transaction went with it -- a new connection to where this one was
 * (4.3.0): either way the next transaction. Refused once where the connection
 * was lost while a commit was under way, which may have been made. */
int zg_renew(zg_conn *c);

/* Makes this connection take turns with every other process using the same
 * PATH, so that no two of them are inside the server's storage engine at once.
 * WAIT_SECONDS bounds how long a call will wait for its turn; 0 means wait for
 * as long as it takes. Answers 1, or 0 with the reason in zg_error.
 *
 * WHY A CLIENT HAS TO DO THIS. ZiguratIP serves each connection on its own
 * thread and gives each thread its own transaction -- Memory::transaction is
 * `static thread_local' -- but the two streams a transaction reads and writes
 * through, MVCCS/memory.hpp's `_hexmap_io' and `_data_io', are one pair shared
 * by all of them. Memory::_pointer seeks one of them and then reads it, and
 * takes no lock over the pair (Memory::truncate, on the same streams, takes
 * both _hexmap_access and _data_access). Two threads in there at once
 * therefore read from each other's file position. What comes back is
 * `hexmap ends inside the chunk at NNNNN' -- and with four clients it is
 * sometimes worse than an exception: the server dies and takes the store with
 * it. Measured, repeatedly, with a program that does nothing but claim and
 * release a row.
 *
 * ZiguratIP IS NOT OURS TO FIX -- cocolog uses it and does not modify it -- so
 * cocolog stays out of the way instead. The lock is held for the length of one
 * CALL and not for a transaction: the server's thread is blocked reading the
 * socket between calls and is not in the engine then, so serialising the calls
 * is enough to keep the engine single-threaded while leaving the interpreters
 * to run at the same time as each other. Which is the point: four
 * interpreters, proving concurrently, taking turns only on the wire.
 *
 * flock(2) is what it is built on, so it holds between processes on one
 * machine and is released by the kernel if one of them dies -- a worker killed
 * mid-call cannot wedge the rest. Workers on DIFFERENT machines share no such
 * file and this does nothing for them; see STATUS.md. */
int zg_serialise(zg_conn *c, const char *path, int wait_seconds);

/* Whether this connection is the embedded engine rather than a socket.
 * The vector calls below are wire-only, and the caller that installs the
 * tensor hooks needs to know not to on an embedded store. */
int zg_embedded(zg_conn *c);

/* From here on every thread but the one that opened C, a socket, dials one of
 * its own at its first call down it, with a transaction of its own, and closes
 * it as the thread ends. Without this the threads share the one, which is
 * theirs to take turns at. An embedded store's threads each have a session
 * whatever is said. */
void zg_each_thread(zg_conn *c);

/* THE CALLING THREAD WORKS FOR GREEN TASK G from here on, 0 for itself (4.4.0):
 * each task has a session of C's, or a socket, and a transaction of its own,
 * as a thread has, on the connection's own thread too. Answers whom it worked
 * for. zg_guest_done says that the task is done with its session for C, whose
 * transaction is over: the next task that wants one has it, but where
 * zg_isolate was called, which keeps it the task's till it has ENDED (0: it is
 * the task's still). zg_guests_end frees what is left of the sessions of the
 * tasks from LO on. */
long long zg_guest(long long g);
int  zg_guest_done(zg_conn *c, int ended);
void zg_guests_end(long long lo);

/* Is the calling thread the one that opened this connection, and at work for
 * whom it was then (zg_guest)? Every other
 * thread has a session (or, after zg_each_thread, a socket) and a transaction
 * of its own, which IT commits; where the threads share the one, or processes
 * take turns (zg_serialise), it is true of each. */
int zg_owns(zg_conn *c);

/* A green task, or a thread that is not C's owner, has made a call of a
 * program's own down it, and nothing has committed it: zg_owed says so until
 * its next commit or rollback (4.3.0). Nobody else will, and the session's end
 * rolls it back. */
void zg_owe(zg_conn *c);
int zg_owed(zg_conn *c);

/* The page a row has to fit inside, or 0 when this end cannot know it --
 * which is every connection over the wire, because a server's page is its
 * store's, on its own machine, and no call in the protocol asks. The
 * embedded engine answers exactly, from the store's own mark. See
 * zg_page_size in zigurat.c. */
long long zg_page_size(zg_conn *c);

/* The last failure on this connection, or "" if there has not been one. */
const char *zg_error(const zg_conn *c);

/* The transaction the server opened when this connection was made. With the
 * shipped NON-AUTOCOMMIT setting the transaction IS the connection: everything
 * done down it is one transaction until commit or rollback. */
uint64_t zg_transaction_id(zg_conn *c);

/* ---- verbs ---- */

/* Round-trips TEXT through the server. The cheapest proof that a connection
 * works, and what the test uses first. */
int zg_echo(zg_conn *c, const char *text, char *out, size_t outcap);

/* Compiles a Parsi suite -- TABLE, SEQUENCE, PROCEDURE, CLASS, PAGE, TYPE,
 * ENUM declarations. A bare statement is not a suite and comes back as an
 * error. Limited to ZG_MAX_TEXT. */
int zg_compile(zg_conn *c, const char *suite);

/* Names the procedure to run. The IN parameters go out after this, as fields,
 * and then the results are read. */
int zg_call(zg_conn *c, const char *procedure);
/* the pipelined pair: send N calls (each followed by its arguments), then
 * wait for each in order and read its answer -- see zigurat.c */
int zg_call_send(zg_conn *c, const char *procedure);
int zg_call_wait(zg_conn *c, const char *procedure);

/* The server's own verb: from here on it commits after every call of this
 * connection, each by itself (ZiguratIP 1.0.10; through 1.0.9 after the next
 * call alone). An embedded store has no such verb, and says so. */
int zg_auto_commit(zg_conn *c, int on);
/* cocolog's (zigurat_auto_commit/1): the caller commits after each call the
 * PROGRAM makes, and the knowledge base's own calls on this connection stay in
 * their transaction. Kept here because a connection is what it is said of;
 * nothing goes down the wire. */
void zg_set_commit_each(zg_conn *c, int on);
int zg_commit_each(zg_conn *c);
int zg_isolate(zg_conn *c, zg_isolation_t level);
int zg_commit(zg_conn *c);
int zg_rollback(zg_conn *c);

/* How often what was written down this connection may not be there (3.63.1):
 * it moves at every rollback, every commit that failed, and every
 * zg_unsettle -- a call a program made of a procedure of its own, which may
 * have changed any row. A caller that remembers what the rows hold believes
 * it only while this stands where it read it. */
uint32_t zg_unsure(zg_conn *c);
void zg_unsettle(zg_conn *c);

/* The transaction of the connection's owner is not to be committed, WHY says
 * why: its writes were given up part way, each call of them having succeeded
 * (4.3.0). Every commit is refused with WHY until a rollback. */
void zg_bar(zg_conn *c, const char *why);

/* Reads the next result byte. An EXCEPTION_THROWN is turned into a failure
 * with the server's message in zg_error(), and the exception's message is
 * consumed -- so the stream is left in step and the connection may be used
 * again. */
int zg_result(zg_conn *c, zg_result_t *out);

/* After CURSOR_OPEN: the column names, comma separated. */
int zg_columns(zg_conn *c, char *out, size_t outcap);

/* Reads results until SUCCESSFUL_DONE, throwing the rows away. Use it when a
 * procedure's output does not matter but the stream still has to be left
 * clean. Rows are skipped by COLUMN COUNT, so the caller must say how many
 * fields a fetched row has -- the protocol does not carry that. Pass 0 when
 * the procedure produces no cursor. */
int zg_drain(zg_conn *c, unsigned row_fields);

/* ---- writing parameters ---- */

int zg_write_bool(zg_conn *c, int v);
int zg_write_int(zg_conn *c, int32_t v);
int zg_write_long(zg_conn *c, int64_t v);
int zg_write_double(zg_conn *c, double v);
int zg_write_string(zg_conn *c, const char *s);   /* up to ZG_MAX_STRING */
int zg_write_text(zg_conn *c, const char *s);     /* up to ZG_MAX_TEXT   */

/* A Vector<Double> parameter: N doubles as one field. The wire form is the
 * type layer's own -- the vector TDB, a u32 count, then each element as
 * zg_write_double sends it, tag and all, because binarystream serialises
 * elements through their own operators. Not offered on an embedded
 * connection: the Cicili MVCCS engine's columns are int64 and text, so the
 * embedded arrangement keeps model parameters in clause chunks instead. */
int zg_write_dvector(zg_conn *c, const double *v, uint32_t n);

/* ---- reading fields ---- */
/* IS_NULL may be NULL if the caller does not care; a null field leaves the
 * value untouched. A string or text that does not fit is an error rather than
 * a truncation. */

int zg_read_bool(zg_conn *c, int *v, int *is_null);
int zg_read_int(zg_conn *c, int32_t *v, int *is_null);
int zg_read_long(zg_conn *c, int64_t *v, int *is_null);
int zg_read_double(zg_conn *c, double *v, int *is_null);
int zg_read_string(zg_conn *c, char *buf, size_t cap, int *is_null);
int zg_read_text(zg_conn *c, char *buf, size_t cap, int *is_null);

/* Reads a Text field into a buffer this call allocates. The caller frees it.
 * Text is the only field big enough to be worth not putting on the stack. */
int zg_read_text_alloc(zg_conn *c, char **out, size_t *len, int *is_null);

/* Reads a Vector<Double> field into OUT, up to CAP elements; *N says how
 * many arrived. A vector wider than CAP is an error rather than a
 * truncation, like the strings. Not offered on an embedded connection. */
int zg_read_dvector(zg_conn *c, double *out, uint32_t cap, uint32_t *n,
                    int *is_null);

/* Skips one field of any type, reading exactly as many bytes as its
 * type-descriptor byte says it has. This is what makes zg_drain able to walk
 * past a row it does not want without knowing the column types. */
int zg_skip_field(zg_conn *c);

/* Reads one field of ANY type, dispatching on its type-descriptor byte the
 * way zg_skip_field does -- this is what lets a caller take a cursor's rows
 * without knowing the column types in advance. *KIND answers what arrived:
 *
 *   ZG_F_NULL    nothing (the null bit was set); no output is touched
 *   ZG_F_LONG    a Bool, Int or Long -- in *I
 *   ZG_F_DOUBLE  a Double            -- in *D
 *   ZG_F_TEXT    a String or Text    -- in TEXT (cap CAP), NUL-terminated
 *   ZG_F_VECTOR  a Vector: *VECLEN elements FOLLOW, each a whole field of
 *                its own; read each with another zg_read_field
 *
 * Text wider than CAP is an error, like the typed reads. Wire only: an
 * embedded connection's fields do not carry descriptors this side can see,
 * so there it answers 0 with the error saying so. */
#define ZG_F_NULL   0
#define ZG_F_LONG   1
#define ZG_F_DOUBLE 2
#define ZG_F_TEXT   3
#define ZG_F_VECTOR 4
int zg_read_field(zg_conn *c, int *kind, int64_t *i, double *d,
                  char *text, size_t cap, uint32_t *veclen);

/* AN EMBEDDED STORE'S STANDBY (3.82.0), refused on a server's connection.
 * zg_repl_info writes the store's replica state, a `key value' line each
 * (store, role, standby, follows, secret, position); zg_repl_set does WHAT --
 * "replicate" ARG=HOST:PORT[,HOST:PORT...] (and syncs each now), "off",
 * "promote"; zg_repl_serve makes this process the standby, listening on SPEC
 * ([HOST:]PORT), and answers only when it can serve no more. FOLLOW, when
 * not "", is the one store whose commits it takes. SECRET (4.7.0) names the
 * file that both ends hold: "" the one the store has, "none" no more. */
int zg_repl_info(zg_conn *c, char *out, size_t cap);
int zg_repl_set(zg_conn *c, const char *what, const char *arg, const char *secret);
int zg_repl_serve(zg_conn *c, const char *spec, const char *follow, const char *secret);

/* The standby's wire, for embed/embed.cicili: a handle, or null with the
 * reason in ERR; send and recv move all N bytes or answer 0. SECRET, when not
 * "", is the file that keys it. A dialed connection is made, its handshake
 * over, within TIMEOUT_SECONDS, and waits as long at most for a read or a
 * write; an accepted one waits IDLE_SECONDS, after which it is dropped, and
 * has HANDS seconds for its handshake. zg_net_until sets the moment by which
 * all that is read from then on is to be there: until it is called again, the
 * moment the handshake had. */
void *zg_net_dial(const char *spec, const char *secret, int timeout_seconds,
                  char *err, size_t cap);
int   zg_net_listen(const char *spec, char *err, size_t cap);
void *zg_net_accept(int lfd, const char *secret, int idle_seconds, int hands,
                    int *stop, char *why, size_t cap);
int   zg_net_secret(const char *secret, char *err, size_t cap);
void  zg_net_until(void *w, int seconds);
int   zg_net_send(void *w, const void *p, size_t n);
int   zg_net_recv(void *w, void *p, size_t n);
void  zg_net_close(void *w);
void  zg_net_unlisten(int lfd);

#ifdef __cplusplus
}
#endif

#endif /* ZIGURAT_C_H */

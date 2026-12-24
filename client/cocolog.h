/* cocolog.h -- cocolog in a C or C++ program (4.9.0).
 *
 *     cocolog *c = cocolog_open(NULL, err, sizeof err);
 *     cocolog_consult_text(c, "p(1). p(two).", "mine", NULL);
 *     cocolog_query *q = cocolog_query_open(c, "p(X)");
 *     while (cocolog_next(q, 0) == COCOLOG_YES) {
 *       char *x = cocolog_value(q, "X");  puts(x);  cocolog_free(x);
 *     }
 *     cocolog_query_close(q);
 *     cocolog_close(c);
 *
 * Link with -lcocolog. MODULES.md, "cocolog in a C program", says the rest.
 *
 * AN ENGINE IS A PROGRAM AND ONE SEARCH OF IT AT A TIME. A process may have as
 * many as it likes, on as many threads; one engine is in one call at a time. What
 * they share is the process's: the libraries and modules that are loaded, the
 * operators, flag/3's flags, and where the knowledge base is.
 *
 * WHAT A LOAD HAS TO REPORT -- a clause it refuses, a warning -- goes to stderr, as
 * the command's does, and what the program writes to stdout.
 */
#ifndef COCOLOG_H
#define COCOLOG_H
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

typedef struct cocolog       cocolog;        /* an engine: a machine and its program */
typedef struct cocolog_query cocolog_query;  /* one goal's search */

/* what a call answers */
#define COCOLOG_NO       0   /* no (more) answers */
#define COCOLOG_YES      1   /* an answer, or: done */
#define COCOLOG_MORE     2   /* the inferences allowed ran out: ask again */
#define COCOLOG_HALT     3   /* the program called halt/0,1: cocolog_halt_status */
#define COCOLOG_ERROR   -1   /* cocolog_error says what */
#define COCOLOG_MEMORY  -2   /* out of memory: only cocolog_close may follow */
#define COCOLOG_MISUSE  -3   /* out of its order, inside another call, or on a thread not its own */

typedef struct cocolog_options {
  size_t      size;         /* sizeof(cocolog_options): what this program was compiled with */
  const char *library;      /* the directory that holds library/ and lib/swipl/; NULL looks
                               beside the shared library. $COCOLOG_LIBRARY goes before both */
  const char *store;        /* a knowledge base in a directory, as --embed */
  const char *kb;           /* its name there or at a server, "main" */
  const char *host, *port;  /* a server's, "127.0.0.1" and "2160" */
  int         timeout;      /* seconds a server may take, 20 */
  uint64_t    stack_limit;  /* bytes a search may take, 0 for the default, 1 GB */
} cocolog_options;          /* store, kb, host and port all NULL: no knowledge base */

const char *cocolog_version(void);

/* An engine, or NULL and ERR why. The first one of a process settles where the
   libraries are and what knowledge base its engines are over. */
cocolog *cocolog_open(const cocolog_options *options, char *err, size_t errlen);
/* ...ended: what was not committed is rolled back. A query of it is closed. */
int cocolog_close(cocolog *c);

/* A program read: COCOLOG_YES, and CLAUSES (where not NULL) how many. HALT where a
   goal of its own halted, with what stood before it read. */
int cocolog_consult_text(cocolog *c, const char *text, const char *name, size_t *clauses);
int cocolog_consult_file(cocolog *c, const char *path, size_t *clauses);

/* The knowledge base's, YES where there is none. A commit refused because another
   session took a clause first is an ERROR: roll back, and make the turn again. */
int cocolog_commit(cocolog *c);
int cocolog_rollback(cocolog *c);

/* A goal's search, one at a time an engine; NULL and cocolog_error where it does not
   read. Its answers come one a call. */
cocolog_query *cocolog_query_open(cocolog *c, const char *goal);
int cocolog_next(cocolog_query *q, uint64_t inferences);   /* 0: as many as it takes */
int cocolog_last(const cocolog_query *q);                  /* nothing is left to try */
uint64_t cocolog_inferences(const cocolog_query *q);
int cocolog_query_close(cocolog_query *q);

/* The answer in hand. The named variables, and a variable's value as text: as
   writeq/1 writes it, or as write/1 does. A text is the caller's: cocolog_free. */
size_t cocolog_vars(const cocolog_query *q);
const char *cocolog_var(const cocolog_query *q, size_t i);
char *cocolog_value(cocolog_query *q, const char *var);
char *cocolog_text(cocolog_query *q, const char *var);
char *cocolog_answer(cocolog_query *q);                    /* the goal, as it was proved */

/* The search as text, to go on from in another engine, process or day. A knowledge
   base has the program there; over none, consult it again before the first next.
   What the search has written and not committed is not in the text. */
char *cocolog_freeze(cocolog_query *q);
cocolog_query *cocolog_thaw(cocolog *c, const char *frozen);

const char *cocolog_error(const cocolog *c);               /* until the engine's next call */
char *cocolog_error_term(const cocolog *c);                /* the ball, or NULL; cocolog_free */
int cocolog_halt_status(const cocolog *c);
void cocolog_free(void *text);

/* A C function as a predicate of every engine: 1 where it holds, 0 where it fails, or
   what a coco_m_*_error answered. It calls no function above but cocolog_free. */
typedef struct cocolog_call cocolog_call;
typedef int (*cocolog_fn)(cocolog_call *call, size_t goal, void *data);
int cocolog_register(const char *name, uint32_t arity, cocolog_fn fn, void *data);

#ifndef COCOLOG_BUILD
/* What it reads its arguments with, and answers with: a loadable module's functions
   (lib/sdk.cicili), a term an index */
size_t      coco_m_arg(cocolog_call *, size_t goal, uint32_t i);    /* from 0 */
int         coco_m_is_var(cocolog_call *, size_t);
const char *coco_m_atom(cocolog_call *, size_t);                    /* NULL for no atom */
int         coco_m_int(cocolog_call *, size_t, int64_t *);
int         coco_m_float(cocolog_call *, size_t, double *);
int         coco_m_text(cocolog_call *, size_t, char *, size_t);
char       *coco_m_term_text(cocolog_call *, size_t);               /* cocolog_free */
int         coco_m_unify(cocolog_call *, size_t, size_t);
int         coco_m_unify_atom(cocolog_call *, size_t, const char *);
int         coco_m_unify_int(cocolog_call *, size_t, int64_t);
int         coco_m_unify_float(cocolog_call *, size_t, double);
size_t      coco_m_new_int(cocolog_call *, int64_t);
size_t      coco_m_new_atom(cocolog_call *, const char *);
size_t      coco_m_nil(cocolog_call *);
size_t      coco_m_cons(cocolog_call *, size_t head, size_t tail);
int         coco_m_type_error(cocolog_call *, const char *type, size_t culprit);
int         coco_m_domain_error(cocolog_call *, const char *domain, size_t culprit);
int         coco_m_instantiation_error(cocolog_call *);
#endif

#ifdef __cplusplus
}
#endif
#endif

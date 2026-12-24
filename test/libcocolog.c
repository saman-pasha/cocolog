/* A program that holds cocolog (4.9.0): what test/libcocolog.pl runs, one check a
 * word on the command line, over client/cocolog.h alone. Each prints a line or more
 * and exits 0; the case compares them. Built twice, over libcocolog.so and .a.
 *
 *     host WORD DIR [LIBRARY]
 */
#include <cocolog.h>
#include <dlfcn.h>
#include <locale.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* names the interpreter has too, this program's own: a library that showed its
 * three thousand would take these for its, or give its own for these */
int opts = 7;
void usage(void) { puts("this program's own usage"); }
int claim(void) { return 9; }

static cocolog_options o;
static char err[1024];

static cocolog *opened(void)
{
  cocolog *c = cocolog_open(&o, err, sizeof err);
  if (c == NULL) { printf("not opened: %s\n", err); exit(1); }
  return c;
}

/* every answer of GOAL on a line, `Var=Value' and a bar, and how it ended */
static void ask(cocolog *c, const char *goal, uint64_t budget)
{
  cocolog_query *q = cocolog_query_open(c, goal);
  int rc, more = 0;
  size_t i;
  if (q == NULL) { printf("not read: %s\n", cocolog_error(c)); return; }
  while ((rc = cocolog_next(q, budget)) == COCOLOG_YES || rc == COCOLOG_MORE) {
    if (rc == COCOLOG_MORE) { more++; continue; }
    for (i = 0; i < cocolog_vars(q); i++) {
      char *v = cocolog_value(q, cocolog_var(q, i));
      printf("%s=%s ", cocolog_var(q, i), v);
      cocolog_free(v);
    }
    printf("%s", cocolog_last(q) ? "last | " : "| ");
  }
  if (rc == COCOLOG_NO) printf("no");
  if (rc == COCOLOG_HALT) printf("halt(%d)", cocolog_halt_status(c));
  if (rc < 0) {
    char *t = cocolog_error_term(c);
    printf("%d %s [%s]", rc, cocolog_error(c), t ? t : "-");
    cocolog_free(t);
  }
  if (more) printf(" after stops");
  printf("\n");
  cocolog_query_close(q);
}

/* ---- a C function as a predicate ------------------------------------------- */
static cocolog *held;
static cocolog_query *held_q;

static int add(cocolog_call *k, size_t g, void *data)
{
  int64_t a, b;
  ++*(int *) data;
  if (!coco_m_int(k, coco_m_arg(k, g, 0), &a)) return coco_m_type_error(k, "integer", coco_m_arg(k, g, 0));
  if (!coco_m_int(k, coco_m_arg(k, g, 1), &b)) return coco_m_type_error(k, "integer", coco_m_arg(k, g, 1));
  return coco_m_unify_int(k, coco_m_arg(k, g, 2), a + b);
}
/* the calls a predicate may not make, each refused */
static int inside(cocolog_call *k, size_t g, void *data)
{
  char t[100];
  (void) data;
  snprintf(t, sizeof t, "%d %d %d %d", cocolog_next(held_q, 0), cocolog_query_close(held_q), cocolog_close(held),
           cocolog_consult_text(held, "x.", NULL, NULL));
  return coco_m_unify_atom(k, coco_m_arg(k, g, 0), t);
}
static int point(cocolog_call *k, size_t g, void *data)
{
  char t[40];
  (void) data;
  snprintf(t, sizeof t, "%.1f", 1.5);
  return coco_m_unify_atom(k, coco_m_arg(k, g, 0), t);
}

static void predicates(void)
{
  int calls = 0;
  cocolog *c;
  cocolog_register("c_add", 3, add, &calls);
  c = opened();
  ask(c, "c_add(2, 40, X)", 0);
  ask(c, "c_add(2, 40, 41)", 0);
  ask(c, "catch(c_add(2, foo, _), error(E, _), true)", 0);
  ask(c, "c_late(X)", 0);
  cocolog_register("c_late", 1, inside, NULL);      /* a goal of the name has failed already */
  held = c;
  held_q = cocolog_query_open(c, "c_late(X)");
  if (cocolog_next(held_q, 0) == COCOLOG_YES) { char *v = cocolog_text(held_q, "X"); printf("refused inside: %s\n", v); cocolog_free(v); }
  cocolog_query_close(held_q);
  printf("%d calls; mine: %d %d\n", calls, opts, claim());
  cocolog_close(c);
}

/* ---- a goal stopped and gone on with, at every budget there is --------------- */
static const char *program =
  ":- dynamic cnt/1. cnt(0).\n"
  "app([], L, L). app([H|T], L, [H|R]) :- app(T, L, R).\n"
  "nrev([], []). nrev([H|T], R) :- nrev(T, S), app(S, [H], R).\n"
  "r(1). r(2). r(3). r(4).\n"
  "k(X, Y) :- ( r(X), X > 2 -> Y = big(X) ; Y = none ).\n"
  "n(X) :- r(X), \\+ X = 2, once(r(_)), X \\== 4.\n"
  "g(R) :- catch(( r(X), X > 2, throw(got(X)) ), got(Y), R = caught(Y)).\n"
  "bump :- retract(cnt(N)), N1 is N + 1, assertz(cnt(N1)).\n"
  "side(X) :- r(X), bump, bump.\n"
  "s(X) :- setup_call_cleanup(bump, r(X), bump).\n"
  "fa(L) :- findall(X-Y, ( r(X), r(Y), X < Y ), L), length(L, N), N > 0.\n"
  "big(N, L) :- numlist(1, N, L0), nrev(L0, L1), nrev(L1, L), garbage_collect.\n"
  "long(N) :- findall(X, between(1, 3000, X), L), length(L, N).\n";
static const char *goals[] = {
  "nrev([1,2,3,4,5,6,7], R)", "k(X, Y)", "n(X)", "g(R)", "side(X)", "s(X)", "fa(L)", "big(9, L)",
  "atom_concat(X, Y, abc)", "between(1, 5, X), X > 3", "catch(atom_length(_, _), E, true)", "nosuch(1)",
  "side(X), X > 1, !, cnt(N)", "retract(r(X)), X > 2", "maplist([A, B]>>(B is A * 2), [1, 2, 3], L)", "long(N)", NULL };

static cocolog *programmed(void)
{
  cocolog *c = opened();
  if (cocolog_consult_text(c, program, "program", NULL) != COCOLOG_YES) { printf("consult: %s\n", cocolog_error(c)); exit(1); }
  return c;
}
/* AWAY: at each stop the search goes on in another engine, from its text */
static unsigned long long run_one(const char *goal, uint64_t budget, int away, char *out, size_t cap, long *stops)
{
  cocolog *c = programmed();
  cocolog_query *q = cocolog_query_open(c, goal);
  unsigned long long inf;
  size_t k = 0, i;
  int rc;
  while ((rc = cocolog_next(q, budget)) == COCOLOG_YES || rc == COCOLOG_MORE) {
    if (rc == COCOLOG_MORE) {
      ++*stops;
      if (away) {
        char *f = cocolog_freeze(q);
        cocolog *c2 = programmed();
        cocolog_query *q2;
        cocolog_query_close(q); cocolog_close(c);
        q2 = cocolog_thaw(c2, f);
        if (q2 == NULL) { printf("thaw: %s\n", cocolog_error(c2)); exit(1); }
        cocolog_free(f);
        cocolog_consult_text(c2, program, "program", NULL);     /* no knowledge base has it */
        c = c2; q = q2;
      }
      continue;
    }
    for (i = 0; i < cocolog_vars(q); i++) {
      char *v = cocolog_value(q, cocolog_var(q, i)), *p, *e;
      for (p = v; *p; p++)                                      /* a variable's name is its cell's */
        if (p[0] == '_' && p[1] == 'G') { e = p + 2; while (*e >= '0' && *e <= '9') e++; memmove(p + 1, e, strlen(e) + 1); }
      k += (size_t) snprintf(out + k, cap - k, "%s=%s ", cocolog_var(q, i), v);
      cocolog_free(v);
    }
    k += (size_t) snprintf(out + k, cap - k, "| ");
  }
  snprintf(out + k, cap - k, "%d %s", rc, rc < 0 ? cocolog_error(c) : "");
  inf = cocolog_inferences(q);
  cocolog_query_close(q);
  cocolog_close(c);
  return inf;
}
static void budgets(int away, int most)
{
  static char want[65536], got[65536];
  long stops = 0, none = 0;
  int g, b, differ = 0;
  for (g = 0; goals[g]; g++) {
    unsigned long long inf = run_one(goals[g], 0, 0, want, sizeof want, &none);
    if (away && (strstr(goals[g], "side") || strstr(goals[g], "s(X)") == goals[g] || strstr(goals[g], "retract"))) continue;
    for (b = 1; b <= most; b++) {
      long s = stops;
      unsigned long long i2 = run_one(goals[g], (uint64_t) b, away, got, sizeof got, &stops);
      if (strcmp(want, got) || inf != i2) { if (differ++ < 5) printf("%s at %d: %llu %s, not %llu %s\n", goals[g], b, i2, got, inf, want); }
      if (stops == s) break;
    }
  }
  printf("%d differ, %s\n", differ, stops > 100 ? "stopped" : "hardly stopped");
}

/* ---- threads: an engine each ---------------------------------------------------- */
static const char *files;
static pthread_barrier_t gate;
static int wrong[3];
static void *loads(void *arg)
{
  int me = (int) (size_t) arg, i;
  cocolog *c = cocolog_open(&o, NULL, 0);
  for (i = 0; i < 200; i++) {
    char g[600], *v = NULL;
    cocolog_query *q;
    snprintf(g, sizeof g, "use_module('%s/s%d.pl'), findall(X, s%d(X), L)", files, i, i);
    pthread_barrier_wait(&gate);
    q = cocolog_query_open(c, g);
    if (cocolog_next(q, 0) == COCOLOG_YES) v = cocolog_value(q, "L");
    if (v == NULL || strcmp(v, "[one]")) wrong[me]++;
    cocolog_free(v);
    cocolog_query_close(q);
  }
  cocolog_close(c);
  return NULL;
}
static void *elsewhere(void *arg)
{
  static int rc;
  rc = cocolog_consult_text((cocolog *) arg, "y.", NULL, NULL);
  return &rc;
}

int main(int argc, char **argv)
{
  const char *word = argc > 1 ? argv[1] : "", *dir = argc > 2 ? argv[2] : ".";
  char a[4096], b[4096];
  cocolog *c;
  size_t n = 0;
  o.size = sizeof o;
  if (argc > 3) o.library = argv[3];
  snprintf(a, sizeof a, "%s/a", dir);
  snprintf(b, sizeof b, "%s/b", dir);

  if (!strcmp(word, "answers")) {
    c = opened();
    printf("%d %zu\n", cocolog_consult_text(c, "p(1). p('A b'). p(\"s\"). p(f(X, X)).", "mine", &n), n);
    ask(c, "p(X), X \\= f(_, _)", 0);
    ask(c, "member(X-Y, [1-a, 2-b])", 0);
    ask(c, "X is 1 / 0", 0);
    ask(c, "throw(mine(1))", 0);
    ask(c, "foo(", 0);
    ask(c, "true, halt(3)", 0);
    ask(c, "X = after", 0);
    ask(c, "assoc_to_keys(t, L), length(L, N)", 0);
    ask(c, "setup_call_cleanup(true, member(X, [1, 2]), assertz(cleaned))", 0);
    ask(c, "cleaned", 0);
    printf("%d\n", cocolog_consult_file(c, "/no/such/file.pl", NULL));
    cocolog_close(c);
    c = opened();                                     /* the first one's program is not this one's */
    ask(c, "catch(p(_), error(E, _), true)", 0);
    cocolog_close(c);
  } else if (!strcmp(word, "predicates")) predicates();
  else if (!strcmp(word, "budgets")) budgets(0, 60);
  else if (!strcmp(word, "elsewhere")) budgets(1, 12);
  else if (!strcmp(word, "halts")) {
    static const char *f[] = { "directive", "condition", "later", "now", "main", NULL };
    int i;
    for (i = 0; f[i]; i++) {
      c = opened();
      snprintf(a, sizeof a, "%s/%s.pl", dir, f[i]);
      printf("%s %d(%d) ", f[i], cocolog_consult_file(c, a, NULL), cocolog_halt_status(c));
      snprintf(a, sizeof a, "catch(consult('%s/%s.pl'), _, true)", dir, f[i]);
      ask(c, a, 0);
      ask(c, "before(X)", 0);
      cocolog_close(c);
    }
    snprintf(a, sizeof a, "catch(use_module('%s/module.pl'), _, true)", dir);
    c = opened(); ask(c, a, 0); cocolog_close(c);
    c = opened(); ask(c, a, 0); cocolog_close(c);      /* it did not fail, so it is no failed one */
  } else if (!strcmp(word, "store")) {
    cocolog *c2;
    cocolog_query *q;
    char *f;
    o.store = a;
    c = opened();
    cocolog_consult_text(c, "e(1). e(2). e(3).", "stored", NULL);
    ask(c, "assertz(w(1))", 0);
    printf("commit %d\n", cocolog_commit(c));
    ask(c, "assertz(w(2)), retract(w(1))", 0);
    printf("rollback %d\n", cocolog_rollback(c));
    ask(c, "w(X)", 0);
    c2 = opened();                                    /* the same store, another session */
    ask(c, "assertz(w(3))", 0);
    ask(c2, "w(X)", 0);
    ask(c2, "retract(w(1))", 0);
    printf("commit %d\n", cocolog_commit(c2));
    ask(c, "retract(w(1))", 0);
    printf("commit %d, %s\n", cocolog_commit(c), strstr(cocolog_error(c), "another session") ? "another session was first" : cocolog_error(c));
    printf("rollback %d\n", cocolog_rollback(c));
    o.store = b;
    printf("another store: %s\n", cocolog_open(&o, err, sizeof err) == NULL && strstr(err, "/a, and a process has one") ? "refused" : "opened");
    q = cocolog_query_open(c, "e(X)");
    cocolog_next(q, 0);
    f = cocolog_freeze(q);
    snprintf(b, sizeof b, "%s/frozen", dir);
    { FILE *out = fopen(b, "w"); fputs(f, out); fclose(out); }
    cocolog_free(f);
    cocolog_close(c); cocolog_close(c2);
  } else if (!strcmp(word, "thawed")) {               /* another process goes on */
    static char text[1 << 20];
    cocolog_query *q;
    FILE *in;
    snprintf(b, sizeof b, "%s/frozen", dir);
    in = fopen(b, "r"); n = fread(text, 1, sizeof text - 1, in); fclose(in);
    o.store = a;
    c = opened();
    q = cocolog_thaw(c, text);
    if (q == NULL) { printf("thaw: %s\n", cocolog_error(c)); return 1; }
    while (cocolog_next(q, 0) == COCOLOG_YES) { char *v = cocolog_value(q, "X"); printf("%s ", v); cocolog_free(v); }
    cocolog_query_close(q);
    text[n / 2] = 0;
    printf("| cut in half: %s", cocolog_thaw(c, text) ? "read" : "refused");
    printf(" | %s\n", cocolog_thaw(c, "nothing of ours") ? "read" : cocolog_error(c));
    ask(c, "e(X)", 0);
    cocolog_close(c);
  } else if (!strcmp(word, "order")) {
    cocolog_query *q;
    pthread_t t;
    void *rc;
    c = opened();
    cocolog_consult_text(c, "p(1). p(2).", NULL, NULL);
    pthread_create(&t, NULL, elsewhere, c); pthread_join(t, &rc);
    printf("on another thread: %d\n", *(int *) rc);
    q = cocolog_query_open(c, "p(X)");
    printf("a second query: %s\n", cocolog_query_open(c, "true") ? "opened" : cocolog_error(c));
    cocolog_next(q, 0);
    printf("a program: %d\n", cocolog_consult_text(c, "p(3).", NULL, NULL));
    printf("closed with a query open: %d\n", cocolog_close(c));
  } else if (!strcmp(word, "owner")) {
    pthread_t t;
    void *rc;
    o.store = a;
    c = opened();
    pthread_create(&t, NULL, elsewhere, c); pthread_join(t, &rc);
    printf("over a store, on another thread: %d\n", *(int *) rc);
    cocolog_close(c);
  } else if (!strcmp(word, "threads")) {
    pthread_t t[3];
    size_t i;
    files = dir;
    pthread_barrier_init(&gate, NULL, 3);
    for (i = 0; i < 3; i++) pthread_create(&t[i], NULL, loads, (void *) i);
    for (i = 0; i < 3; i++) pthread_join(t[i], NULL);
    printf("%d wrong\n", wrong[0] + wrong[1] + wrong[2]);
  } else if (!strcmp(word, "locale")) {
    char t[40];
    if (setlocale(LC_ALL, "de_DE.UTF-8") == NULL) { puts("no locale"); return 0; }
    cocolog_register("point", 1, point, NULL);
    c = opened();
    ask(c, "X is 1.5 + 1.25", 0);
    ask(c, "format(atom(A), '~2f', [1.5]), atom_number('2.5', N)", 0);
    ask(c, "use_module(library(thread)), run_isolated(( X is 1.5 + 1.25, atom_number('2.75', X) ), S)", 0);
    ask(c, "point(P)", 0);
    snprintf(t, sizeof t, "%.1f", 1.5);
    printf("and here %s\n", t);
    cocolog_close(c);
  } else if (!strcmp(word, "memory")) {
    c = NULL;
    o.stack_limit = 8000000;
    c = opened();
    cocolog_consult_text(c, "l(X) :- l([X|X]).", NULL, NULL);
    ask(c, "catch(l(a), error(E, _), true)", 0);
    ask(c, "l(a)", 0);
    ask(c, "X = after", 0);
    cocolog_close(c);
  } else if (!strcmp(word, "nowhere")) {
    o.library = "/nowhere";
    c = cocolog_open(&o, err, sizeof err);
    printf("%s: %s\n", c == NULL ? "refused" : "opened", strstr(err, "/nowhere") ? "names it" : err);
  } else { fprintf(stderr, "host: what is `%s'?\n", word); return 2; }
  return 0;
}

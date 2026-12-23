/* test/cut.c -- a preload that ends a process in the middle of its work,
 * for test/store-kill.pl: at the N-th write it makes into its embedded
 * store, by SIGKILL, which nothing in it can catch.
 *
 * The store's two files are mapped (MAP_SHARED), and every write into them
 * is one memcpy of ZiguratIP's stream buffer (StreamIO/mapbuf.cpp,
 * `xsputn'), but where a file is made longer or cut back, which is an
 * ftruncate: both are counted. A write made is in the file once it is made,
 * whatever becomes of the process: so the store a run leaves is exactly what
 * its first N - 1 writes made of it. A kill at a random moment does the
 * same, and hits a given write once in some thousands of runs.
 *
 *   LD_PRELOAD=cut.so CUT_N=k PROGRAM      dies at its k-th write
 *   LD_PRELOAD=cut.so CUT_N=k CUT_HALF=1   ... with half of it made
 *   ... CUT_LENGTH=1                       only a change of a file's length
 *                                          is counted, of which a run makes
 *                                          a few, each in the middle of
 *                                          making a page or a sync
 *   LD_PRELOAD=cut.so CUT_REPORT=1 ...     dies at none; `CUT count N' on
 *                                          stderr at exit
 *
 * Built by the case that uses it, with the suite's compiler and -O3; never
 * committed built. glibc on Linux only: it interposes memcpy, ftruncate,
 * mmap, mremap and munmap, and makes the calls behind them itself.
 */
#define _GNU_SOURCE
#include <signal.h>
#include <stdarg.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <unistd.h>

static struct { char *at; size_t n; } store[32];
static int stores;
static atomic_long seen;
static long target = -1;
static int half, report, lengths;
/* through a pointer the compiler cannot see past: a memcpy that called
 * memmove by name might be made a memcpy again */
static void *(*volatile copy)(void *, const void *, size_t) = memmove;

__attribute__((constructor)) static void init(void) {
    const char *s = getenv("CUT_N");
    if (s != NULL) target = atol(s);
    half = getenv("CUT_HALF") != NULL;
    lengths = getenv("CUT_LENGTH") != NULL;
    report = getenv("CUT_REPORT") != NULL;
}

static void forget(void *at) {
    for (int i = 0; i < stores; i++)
        if (store[i].at == (char *) at) { store[i] = store[--stores]; return; }
}

static void note(void *at, size_t n) {
    if (stores < 32) { store[stores].at = at; store[stores++].n = n; }
}

void *mmap(void *at, size_t n, int prot, int flags, int fd, off_t from) {
    void *p = (void *) syscall(SYS_mmap, at, n, prot, flags, fd, from);
    if (p != MAP_FAILED && fd >= 0 && (flags & MAP_SHARED) && (prot & PROT_WRITE)) note(p, n);
    return p;
}

void *mremap(void *old, size_t was, size_t n, int flags, ...) {
    va_list ap;
    void *to = NULL, *p;
    int known = 0;
    if (flags & MREMAP_FIXED) { va_start(ap, flags); to = va_arg(ap, void *); va_end(ap); }
    for (int i = 0; i < stores; i++) known |= store[i].at == (char *) old;
    p = (void *) syscall(SYS_mremap, old, was, n, flags, to);
    if (p != MAP_FAILED && known) { forget(old); note(p, n); }
    return p;
}

int munmap(void *at, size_t n) {
    forget(at);
    return (int) syscall(SYS_munmap, at, n);
}

/* whether this write is the last thing this process does */
static int due(void) { return atomic_fetch_add(&seen, 1) + 1 == target; }
static void die(void) {
    kill(getpid(), SIGKILL);
    for (;;) pause();
}

void *memcpy(void *to, const void *from, size_t n) {
    for (int i = 0; i < stores; i++)
        if ((char *) to >= store[i].at && (char *) to < store[i].at + store[i].n) {
            if (!lengths && due()) { if (half) copy(to, from, n / 2); die(); }
            break;
        }
    return copy(to, from, n);
}

int ftruncate(int fd, off_t n) {
    if (stores > 0 && due()) die();
    return (int) syscall(SYS_ftruncate, fd, n);
}

__attribute__((destructor)) static void said(void) {
    char line[64];
    int n;
    if (!report) return;
    n = snprintf(line, sizeof line, "CUT count %ld\n", (long) seen);
    if (write(2, line, (size_t) n) < 0) return;
}

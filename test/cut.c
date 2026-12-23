/* test/cut.c -- a preload that ends a process in the middle of its work,
 * for test/store-kill.pl: at the N-th write it makes into its embedded
 * store, by SIGKILL, which nothing in it can catch, or as the machine under
 * it would end, its power gone.
 *
 * WITH A JOURNAL (4.1.0, ZiguratIP 1.1.0) what it writes is what it asks the
 * kernel for: a pwrite to the journal or to one of the store's two files, a
 * file made longer or cut back, a sync. A commit is two of them, a close some
 * twenty. Each is counted, and the kill is before it is made.
 *
 * WITHOUT ONE (ZIGURATIP_JOURNAL=0) the two files are mapped (MAP_SHARED),
 * and every write into them is one memcpy of ZiguratIP's stream buffer
 * (StreamIO/mapbuf.cpp, `xsputn'), but where a file is made longer or cut
 * back, which is an ftruncate: both are counted, some thousands to a commit.
 * A write made is in the file once it is made, whatever becomes of the
 * process: so the store a run leaves is exactly what its first N - 1 writes
 * made of it. A kill at a random moment does the same, and hits a given write
 * once in some thousands of runs.
 *
 *   LD_PRELOAD=cut.so CUT_N=k PROGRAM      dies at its k-th write
 *   LD_PRELOAD=cut.so CUT_N=k CUT_HALF=1   ... with half of it made
 *   LD_PRELOAD=cut.so CUT_N=k CUT_STOP=s   ... and its machine with it, the
 *                                          store's files left as a disk could
 *                                          have them: what was synced, and of
 *                                          what was written since any pages of
 *                                          4 KB, chosen by S; the length too
 *   ... CUT_LENGTH=1                       only a change of a file's length
 *                                          is counted, of which a run makes
 *                                          a few, each in the middle of
 *                                          making a page or a sync
 *   LD_PRELOAD=cut.so CUT_REPORT=1 ...     dies at none; `CUT count N' on
 *                                          stderr at exit
 *   LD_PRELOAD=cut.so CUT_FULL=FILE ...    dies at none; while FILE is there
 *                                          the disk is full to the store's
 *                                          journal: a commit's write to it is
 *                                          refused (ENOSPC). The program makes
 *                                          FILE and takes it away
 *
 * Built by the case that uses it, with the suite's compiler and -O3; never
 * committed built. glibc on Linux only: it interposes memcpy, ftruncate,
 * pwrite, fsync, fdatasync, mmap, mremap and munmap, and makes the calls
 * behind them itself.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdarg.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>

static struct { char *at; size_t n; } store[32];
static int stores;
static atomic_long seen;
static long target = -1;
static int half, report, lengths;
static unsigned long stop;                      /* 0: the process alone dies */
static const char *full;                        /* while it is there, no room */

/* the files a stop is made of: what of each is on the disk for certain */
static struct { dev_t dev; ino_t ino; char path[256]; char *disk; size_t len; } file[16];
static int files;
/* through a pointer the compiler cannot see past: a memcpy that called
 * memmove by name might be made a memcpy again */
static void *(*volatile copy)(void *, const void *, size_t) = memmove;

__attribute__((constructor)) static void init(void) {
    const char *s = getenv("CUT_N");
    if (s != NULL) target = atol(s);
    half = getenv("CUT_HALF") != NULL;
    lengths = getenv("CUT_LENGTH") != NULL;
    report = getenv("CUT_REPORT") != NULL;
    full = getenv("CUT_FULL");
    if ((s = getenv("CUT_STOP")) != NULL) stop = strtoul(s, NULL, 10) | 1;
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

/* all of the file at FD, and its length in N */
static char *all_of(int fd, size_t *n) {
    struct stat st;
    char *s;
    size_t at = 0;
    if (fstat(fd, &st) != 0 || (s = malloc((size_t) st.st_size + 1)) == NULL) _exit(99);
    while (at < (size_t) st.st_size) {
        ssize_t got = pread(fd, s + at, (size_t) st.st_size - at, (off_t) at);
        if (got <= 0) break;
        at += (size_t) got;
    }
    *n = at;
    return s;
}

/* the file at FD among those a stop is made of, met before it is written:
 * what a process finds there was on the disk when it began */
static int met(int fd) {
    struct stat st;
    char link[64];
    ssize_t n;
    if (stop == 0 || fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) return -1;
    for (int i = 0; i < files; i++)
        if (file[i].dev == st.st_dev && file[i].ino == st.st_ino) return i;
    if (files == 16) return -1;
    snprintf(link, sizeof link, "/proc/self/fd/%d", fd);
    if ((n = readlink(link, file[files].path, sizeof file[files].path - 1)) <= 0) return -1;
    file[files].path[n] = 0;
    file[files].dev = st.st_dev;
    file[files].ino = st.st_ino;
    file[files].disk = all_of(fd, &file[files].len);
    return files++;
}

static void synced(int fd) {
    int i = met(fd);
    if (i < 0) return;
    free(file[i].disk);
    file[i].disk = all_of(fd, &file[i].len);
}

static unsigned long roll(void) {               /* xorshift, seeded by CUT_STOP */
    stop ^= stop << 13; stop ^= stop >> 7; stop ^= stop << 17;
    return stop >> 11;
}

/* each file as a disk could have it: nothing since its last sync, everything,
 * or page by page the one or the other, and its length as either */
static void power_gone(void) {
    for (int i = 0; i < files; i++) {
        int fd = open(file[i].path, O_RDWR), mood = (int) (roll() % 4);
        size_t n = 0, len;
        char *now, *is;
        if (fd < 0) continue;
        now = all_of(fd, &n);
        len = mood == 0 || (mood > 1 && roll() % 2) ? file[i].len : n;
        if ((is = calloc(1, len + 1)) == NULL) _exit(99);
        for (size_t at = 0; at < len; at += 4096) {
            int old = mood == 0 || (mood > 1 && roll() % 2);
            const char *from = old ? file[i].disk : now;
            size_t has = old ? file[i].len : n, take = len - at < 4096 ? len - at : 4096;
            if (at >= has) continue;
            copy(is + at, from + at, has - at < take ? has - at : take);
        }
        syscall(SYS_ftruncate, fd, (off_t) 0);
        for (size_t at = 0; at < len; ) {
            ssize_t put = syscall(SYS_pwrite64, fd, is + at, len - at, (off_t) at);
            if (put <= 0) _exit(99);
            at += (size_t) put;
        }
        syscall(SYS_ftruncate, fd, (off_t) len);
    }
}

/* whether this write is the last thing this process does */
static int due(void) { return atomic_fetch_add(&seen, 1) + 1 == target; }
static void die(void) {
    if (stop != 0) power_gone();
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

/* a commit's write, which follows the journal's header */
static int no_room(int fd, off_t at) {
    char link[64], path[512];
    ssize_t n;
    if (full == NULL || at == 0 || access(full, F_OK) != 0) return 0;
    snprintf(link, sizeof link, "/proc/self/fd/%d", fd);
    if ((n = readlink(link, path, sizeof path - 1)) <= 0) return 0;
    path[n] = 0;
    return strstr(path, "/journal.bin") != NULL;
}

ssize_t pwrite(int fd, const void *s, size_t n, off_t at) {
    (void) met(fd);
    if (no_room(fd, at)) { errno = ENOSPC; return -1; }
    if (!lengths && due()) { if (half) syscall(SYS_pwrite64, fd, s, n / 2, at); die(); }
    return syscall(SYS_pwrite64, fd, s, n, at);
}

/* the store's lock is cut back too, whose holder is written with no pwrite:
 * of no matter, and counted where there is no journal as it always was */
int ftruncate(int fd, off_t n) {
    (void) met(fd);
    if ((stores > 0 || lengths || files > 0 || n > 0) && due()) die();
    return (int) syscall(SYS_ftruncate, fd, n);
}

static int syncs(int fd, long call) {
    int r;
    if (stores == 0 && !lengths && due()) die();
    r = (int) syscall(call, fd);
    if (r == 0) synced(fd);
    return r;
}
int fsync(int fd) { return syncs(fd, SYS_fsync); }
int fdatasync(int fd) { return syncs(fd, SYS_fdatasync); }

__attribute__((destructor)) static void said(void) {
    char line[64];
    int n;
    if (!report) return;
    n = snprintf(line, sizeof line, "CUT count %ld\n", (long) seen);
    if (write(2, line, (size_t) n) < 0) return;
}

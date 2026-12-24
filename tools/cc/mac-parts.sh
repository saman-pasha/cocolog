#!/bin/sh
# tools/cc/mac-parts.sh -- do the parts that only a Mac compiles, compile? (4.9.0)
#
#     sh tools/cc/mac-parts.sh        from the checkout root, after a build
#
# What stands under `@ifdef __APPLE__' is read by no compiler here, and a fault in it
# is met by whoever builds on a Mac next: 3.70.0 to 3.78.21 declared getrlimit(2)
# twice there, and 4.4.0 to 4.8.1 left a `;' out of `ce_parent_of'. So the C and the
# C++ that the build emitted are read once more with those parts in, over stand-ins for
# the Mac's headers: the declarations that the parts use, as Darwin has them. It is a
# check of the syntax and of the names, no build.
#
# Exit 0 clean, 1 with the compiler's words, 2 with nothing emitted to read.
set -u
CC=$(command -v clang || command -v clang-18) && CXX=$(command -v clang++ || command -v clang++-18) || { echo "mac-parts: no clang"; exit 2; }
[ -f cocolog.c ] || { echo "mac-parts: no cocolog.c -- make"; exit 2; }
CICILI=${CICILI:-$HOME/cicili}
D=$(mktemp -d) || exit 2
trap 'rm -rf "$D"; rm -f embed/embed_mac.cpp' EXIT INT TERM
mkdir -p "$D/mach-o"
cat > "$D/libproc.h" <<'H'
#include <stdint.h>
#define PROC_PIDTBSDINFO 3
struct proc_bsdinfo { uint32_t pbi_flags, pbi_status, pbi_xstatus, pbi_pid, pbi_ppid; };
extern "C" int proc_pidinfo(int pid, int flavor, uint64_t arg, void *buffer, int buffersize);
H
printf '#include <stdint.h>\nint _NSGetExecutablePath(char *, uint32_t *);\n' > "$D/mach-o/dyld.h"
printf '#include <locale.h>\n' > "$D/xlocale.h"
printf 'char ***_NSGetEnviron(void);\n' > "$D/crt_externs.h"
# Darwin's <sys/wait.h> brings <sys/resource.h>, <dlfcn.h> its Dl_info
cat > "$D/darwin.h" <<'H'
#define _GNU_SOURCE
#include <time.h>
#include <sys/stat.h>
#include <sys/resource.h>
#include <dlfcn.h>
#define st_mtimespec st_mtim
#define st_atimespec st_atim
#define st_ctimespec st_ctim
unsigned long long clock_gettime_nsec_np(clockid_t);
H
rc=0
in_parts() { sed 's/^ *#ifdef __APPLE__ *$/#if 1/' "$1"; }
in_parts cocolog.c > "$D/cocolog.c"
"$CC" -fsyntax-only -w -include "$D/darwin.h" -I"$D" -Iclient -I"$CICILI/" -DCOCO_GREEN "$D/cocolog.c" || rc=1
for m in modules/*/*.c; do
  grep -q '__APPLE__' "$m" || continue
  in_parts "$m" > "$D/module.c"
  "$CC" -fsyntax-only -w -include "$D/darwin.h" -I"$D" -I"$(dirname "$m")" -I"$CICILI/" "$D/module.c" || rc=1
done
if [ -f embed/embed.cpp ]; then
  in_parts embed/embed.cpp > embed/embed_mac.cpp      # beside its symlinks to ZiguratIP
  "$CXX" -std=gnu++17 -fsyntax-only -w -I"$D" -I"$CICILI/" embed/embed_mac.cpp || rc=1
fi
exit $rc

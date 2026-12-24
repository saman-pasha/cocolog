# cocolog -- a Prolog interpreter that keeps its knowledge base in Zigurat.
#
# WHAT THIS NEEDS, AND WHAT IT DOES NOT TOUCH. cocolog uses two other projects
# and modifies neither:
#
#   Cicili     the language the interpreter is written in. Used at BUILD time:
#              sbcl runs cicili.lisp over the .cicili files and out comes C.
#              Point CICILI at a checkout of it.
#
#   ZiguratIP  the database. Used at RUN time, over a socket, and at setup time
#              through its `parsi' compiler, which turns parsi/*.parsi into
#              objects inside a ZiguratIP home: $(ZIGURATIP)/home, or the
#              one ZIGURATIP_HOME names.
#
# Neither is patched, forked or vendored. The client under client/ speaks
# Zigurat's protocol from C and includes nothing of ZiguratIP's -- libc and
# the sockets API and nothing else. The embedded knowledge base links against
# a BUILT ZiguratIP's Core and StreamIO (point ZIGURATIP at the checkout),
# and the torch module against libtorch, because the one binary carries both.
#
#   make            the C client and the ONE cocolog binary: the interpreter
#                   with the embedded MVCCS engine and the torch module both
#                   linked in, so the four knowledge-base arrangements --
#                   --local, the server, --http, --embed -- are a
#                   runtime choice, never a build
#   make client     just the client
#   make schema     compile the Parsi objects into $(ZIGURATIP_HOME)
#   make test       run the suite (the database tests skip without a server)
#   make clean

CICILI         ?= $(HOME)/cicili
ZIGURATIP      ?= $(HOME)/ZiguratIP
# the home `make schema' compiles into: the one inside the checkout unless
# named (until 2026-10-16 `make schema' refused without ZIGURATIP_HOME,
# where `make' needed ZIGURATIP alone)
ZIGURATIP_HOME ?= $(ZIGURATIP)/home
# `sbcl' BY NAME IS tools/cc/sbcl, because the Cicili step below runs with
# tools/cc first on PATH: it gives the real sbcl an 8192 MB dynamic space
# when that SBCL's default is smaller -- Debian's and Ubuntu's 2.2.9 start
# with 1 GB, and the transpile of cocolog.cicili exhausts it midway, and
# 4096 MB no longer holds it either (tools/cc/sbcl says why). A
# --dynamic-space-size named here (SBCL="sbcl --dynamic-space-size 12288")
# is obeyed as written; COCO_SBCL_HEAP=N changes the 8192.
SBCL           ?= sbcl

# ---- which compiler ---------------------------------------------------------
# CLANG, EVERYWHERE, and the same one for every layer. The interpreter, the
# client, the embedded store and the loadable modules used to be built by
# whatever each step happened to name -- `cc' here, `gcc' in a build.sh,
# `g++' on the link line -- which is three toolchains in one binary and a
# benchmark that cannot say what it measured. CC and CXX are now the single
# answer, exported so every build.sh under modules/ and embed/ inherits it.
#
# Every build is clang, the owner's rule (2026-10-08): CICILI_CC and
# CICILI_CXX choose WHICH clang (clang-18, a path), never gcc, and install/
# refuses a compiler that is not clang. What is also load-bearing is that
# all of it agrees.
#
# CC and CXX name the two WRAPPERS in tools/cc rather than the compilers
# outright, because tools/cc/cxx carries the --gcc-install-dir that Ubuntu
# makes necessary -- clang borrows libstdc++ from the newest gcc it can
# find, and gcc-14's runtime directory ships no C++ headers, so a bare
# clang++ dies on `#include <string>'. tools/cc/README has the detail.
#
# CICILI NAMES ITS COMPILER OUTRIGHT and takes no override, so the one step
# this file does not run itself is reached through tools/cc -- `gcc' and
# `g++' there are two more shims onto the same wrappers, on PATH for that
# step alone. tools/cc/README also has the three-line Cicili patch that
# would retire them.
# `?=' WOULD NOT HAVE WORKED, and did not: make gives CC and CXX built-in
# values of `cc' and `g++', whose origin is `default' rather than
# `undefined', so `CXX ?= ...' leaves g++ in place and the final link went
# on being a gcc link while every other line said clang. Testing the
# origin is what actually means "unless the caller said otherwise".
CICILI_CC      ?= clang
CICILI_CXX     ?= clang++
ifeq ($(origin CC),default)
CC             := $(CURDIR)/tools/cc/cc
endif
ifeq ($(origin CXX),default)
CXX            := $(CURDIR)/tools/cc/cxx
endif
export CICILI_CC
export CICILI_CXX
CFLAGS         ?= -Wall -Wextra -std=c99 -O3 -D_DEFAULT_SOURCE
AR             ?= ar

BUILD          := build
CLIENT_LIB     := $(BUILD)/libcocologc.a
# THE ARCHIVE IS libc AND SOCKETS, and stays that way: tls.o is NOT
# in it. It goes into the cocolog binary instead, beside -lssl -lcrypto,
# and zeytun.c reaches it through WEAK symbols -- so every test/*.cicili
# target, which links only this archive, gets plaintext and needs no
# OpenSSL. Putting it in here made test/shared.cicili fail to link with
# `undefined reference to SSL_free' from a test that speaks only the
# binary protocol.
CLIENT_OBJS    := $(BUILD)/zigurat.o $(BUILD)/zeytun.o

# ---- TLS for the client, when there is any ----------------------------------
# DETECTED RATHER THAN ASSUMED, and the failure is a sentence rather than a
# missing symbol: client/tls.c compiles a stub half without
# COCO_ZT_TLS, so `--https' reports "built without TLS" by name and every
# other thing in the client is unaffected.
#
# Wherever cocolog builds against a ZiguratIP, OpenSSL is already there --
# libCryptography links -lcrypto. This is for the case where it is not.
#
# The probe's source goes to the compiler on its standard input, never
# through a file: through cocolog 3.5.0 it was /tmp/.coco-ssl-probe.c, one
# name for every build on the box, and builds run at once wrote it under
# each other. A probe that read a half-written file said `no', and a build
# whose client objects had TLS in them linked them without -lssl: undefined
# SSL_* symbols at the link (four copies of the tree built at once,
# 2026-10-31).
ZT_TLS_PROBE   := $(shell printf '\043include <openssl/ssl.h>\nint main(void){return 0;}\n' | $(CC) -x c - -o /dev/null -lssl -lcrypto >/dev/null 2>&1 && echo yes || echo no)
ifeq ($(ZT_TLS_PROBE),yes)
ZT_TLS_CFLAGS  := -DCOCO_ZT_TLS
ZT_TLS_LIBS    := -lssl -lcrypto
else
ZT_TLS_CFLAGS  :=
ZT_TLS_LIBS    :=
endif
LIB_SOURCES    := $(wildcard lib/*.cicili)

# `lib' is a directory too, the interpreter's sources, so the target must be phony
.PHONY: all lib client schema test clean check-cicili modules index dialect-check lint docker docker-save

all: client cocolog

# ---- the C client -----------------------------------------------------------
# A static archive rather than a shared object, so nothing linked against it
# needs an rpath or LD_LIBRARY_PATH at run time.

client: $(CLIENT_LIB)

# -fPIC, as the interpreter's and the embedded store's objects are built: the
# same ones go into libcocolog.
$(BUILD)/%.o: client/%.c client/zigurat.h client/zeytun.h
	@mkdir -p $(BUILD)
	$(CC) $(CFLAGS) -fPIC $(ZT_TLS_CFLAGS) -Iclient -c $< -o $@

$(CLIENT_LIB): $(CLIENT_OBJS)
	$(AR) rcs $@ $(CLIENT_OBJS)

$(BUILD)/probe: client/probe.c $(CLIENT_LIB)
	@mkdir -p $(BUILD)
	$(CC) $(CFLAGS) -Iclient client/probe.c -o $@ -L$(BUILD) -lcocologc $(ZT_TLS_LIBS)

# ---- the interpreter --------------------------------------------------------

check-cicili:
	@test -f "$(CICILI)/cicili.lisp" || { \
	  echo "cocolog: set CICILI to a Cicili checkout (looked in $(CICILI))" >&2; \
	  exit 1; }

# THE COMPILER IS RUN FROM ITS OWN DIRECTORY, and the target is named
# absolutely. Cicili takes the working directory it started in as the place its
# own builtins and standard library live (core.lisp sets *cicili-path* from
# getcwd), so running it from anywhere else makes it fail to find
# builtins.cicili. It changes into the target's directory itself before
# compiling, so a relative -I or -L in a target is relative to that file.
# --release is Cicili's own release set (-O3; -falign-loops=32 for C):
# the interpreter ships optimised, matching the engine and the server.
CICILI_RUN = PATH="$(CURDIR)/tools/cc:$$PATH" \
	     sh -c 'cd "$(CICILI)" && $(SBCL) --script cicili.lisp --release "$$1"' cicili

# ONE BINARY. The Cicili run compiles the interpreter and links a plain
# executable; the link below replaces it with the full one -- the embedded
# knowledge base (embed/embed.cicili: the same eighteen procedures the
# server offers, in-process over the Cicili MVCCS engine, so --embed DIR
# opens the store embedded and `swarm' runs its workers as threads of the
# one process the store belongs to) and the torch module
# (modules/torch/coco-torch.cicili: libtorch as cocolog predicates). Both register
# through weak symbols the interpreter already carries, so linking them in
# is all it takes. Which knowledge base a run uses -- --local, the server,
# --http, or --embed -- is then an option, never a build.

# THE LINK NO LONGER MENTIONS LIBTORCH. torch and bigint were objects in
# this line, reached through weak symbols; they are loadable modules under
# modules/ now, so the binary needs neither libtorch nor its -rpath -- and
# a TORCH_LIB default lived here for the link line long after the link
# line stopped reading it. Where libtorch is is modules/torch/build.sh's
# business now, and $LIBTORCH, $TORCH_INCLUDE and $TORCH_LIB are all read
# there. What is left of the C++ dependency is the EMBEDDED STORE, which
# genuinely is part of the binary and genuinely needs libCore.
# AND `make EMBED=0' BUILDS WITHOUT IT, which is the one way to get a cocolog
# on a machine where ZiguratIP will not build. The embedded engine's entry
# points are declared WEAK (CE_WEAK in client/zigurat.c), so leaving the object
# and libCore out of the link leaves them null rather than undefined, and
# `zg_open_embed' already refuses by name when `ce_engine_open' is null --
# "this build carries no embedded engine". So `--local', `--kb'/`--tcp' and
# `--http' all work and only `--embed' is gone. Reported from cicili-lang,
# whose C++ gates use no store at all and which could not get a binary from a
# fresh Ubuntu clone because ZiguratIP's MVCCS would not compile.
#
# THE DEFAULT IS STILL 1, and the full binary is what every suite line, every
# tutorial and every --embed claim in this repository is measured against.
EMBED ?= 1
ifeq ($(EMBED),0)
EMBED_STEP := @echo "   EMBED=0: no embedded store -- --embed will refuse by name"
EMBED_OBJ  :=
EMBED_LIBS :=
else
EMBED_STEP := CICILI="$(CICILI)" ZIGURATIP="$(ZIGURATIP)" sh embed/build.sh
EMBED_OBJ  := embed/.libs/embed.o
EMBED_LIBS := -L"$(ZIGURATIP)/home/lib" -lCore -lStreamIO -Wl,-rpath,"$(ZIGURATIP)/home/lib"
endif

cocolog: check-cicili cocolog.cicili $(LIB_SOURCES) $(CLIENT_LIB) $(BUILD)/tls.o
	$(CICILI_RUN) "$(CURDIR)/cocolog.cicili"
	$(EMBED_STEP)
	$(CXX) -O3 .libs/cocolog.o $(EMBED_OBJ) \
	  -o cocolog \
	  -rdynamic -ldl \
	  $(BUILD)/tls.o -Lbuild -lcocologc $(ZT_TLS_LIBS) -lm -lpthread \
	  $(EMBED_LIBS)

# ---- cocolog in a C program (4.9.0) ------------------------------------------
# THE SAME OBJECTS, linked as a library: client/cocolog.h is what it offers, and
# what it shows (client/libcocolog.map) is that header's names and the functions a
# loadable module calls. The rest -- three thousand names, `main' and `usage' among
# them -- is its own, or a program's would take their place and its theirs. It
# stands beside the binary because its libraries do: it looks for library/ and
# lib/swipl/ in its own directory.
#
#   make lib        ./libcocolog.so (.dylib) and ./libcocolog.a
#
# The archive is one object with every other name made local, for a program that
# is to hold cocolog itself: link it with -rdynamic, or a loadable module does not
# find the functions it calls, and with the libraries in LIB_LINK.
LIB_OBJS := .libs/cocolog.o $(EMBED_OBJ) $(BUILD)/tls.o $(CLIENT_OBJS)
LIB_LINK := $(EMBED_LIBS) $(ZT_TLS_LIBS) -lm -lpthread -ldl
ifeq ($(shell uname -s),Darwin)
LIB_SO   := libcocolog.dylib
LIB_SHOW := -dynamiclib -Wl,-exported_symbols_list,client/libcocolog.exp -Wl,-install_name,@rpath/libcocolog.dylib
else
LIB_SO   := libcocolog.so
LIB_SHOW := -shared -Wl,--version-script=client/libcocolog.map -Wl,-soname,libcocolog.so
endif

# out of the objects `make' left, which it makes only where there are none: `cocolog'
# is a target that is always made again
lib:
	@[ -f .libs/cocolog.o ] && [ -f $(BUILD)/tls.o ] || $(MAKE) cocolog
	$(CXX) -O3 $(LIB_OBJS) -o $(LIB_SO) $(LIB_SHOW) $(LIB_LINK)
ifeq ($(LIB_SO),libcocolog.so)
	ld -r -o $(BUILD)/libcocolog.o $(LIB_OBJS)
	objcopy --wildcard --keep-global-symbol='cocolog_*' --keep-global-symbol='coco_m_*' \
	  --keep-global-symbol='coco_g_foreign_*' --keep-global-symbol=coco_module_register --keep-global-symbol=coco_child_env $(BUILD)/libcocolog.o
	rm -f libcocolog.a
	$(AR) rcs libcocolog.a $(BUILD)/libcocolog.o
endif

# ---- the loadable modules ---------------------------------------------------
# EVERY ONE OF THESE USED TO BE IN THE BINARY, or on its critical path.
# tcp was swept into cocolog.c by the wildcard; torch and bigint were objects
# in the link, reached through weak symbols; curl was already loadable and is
# what the other three were measured against. They are all modules/ now, and
# `make' builds none of them -- which is the point: a cocolog with no libtorch,
# no ZiguratIP headers and no libcurl still builds and still runs.
#
#   make modules        build every one that CAN be built here
#   sh modules/tcp/build.sh   just that one
#
# Each is skipped, loudly, when what it needs is absent. The last line is
# not a module: library(flow/chart)'s tables (library/flow/tables.pl, which
# C function answers each name and with what modes), read out of lib/,
# modules/ and library/ by the cocolog just built -- here because this is
# the step every install runs after `make'. Its SKIPPED line carries the
# reason tools/flow/build.sh gave, since the commonest one -- no ./cocolog,
# after a `make' that stopped -- was otherwise said only by running the
# script by hand.
modules:
	@for m in tcp thread process text regex os signal curl bigint torch tensorflow sha aes der x509 tls ray numpy opencv clay stream; do \
	  printf '%-8s ' "$$m"; \
	  if CICILI="$(CICILI)" ZIGURATIP="$(ZIGURATIP)" sh modules/$$m/build.sh >/dev/null 2>&1; then \
	    echo "built"; \
	  else \
	    echo "SKIPPED (see: sh modules/$$m/build.sh)"; \
	  fi; \
	done
	@printf '%-8s ' flow; \
	  if why=$$(sh tools/flow/build.sh 2>&1 >/dev/null); then \
	    echo "built (library/flow/tables.pl)"; \
	  else \
	    echo "SKIPPED ($$(printf '%s\n' "$$why" | tail -1 | sed 's|^tools/flow/build.sh: ||'); see: sh tools/flow/build.sh)"; \
	  fi

# ---- the schema -------------------------------------------------------------
# Compiled by ZiguratIP's own parsi program into a ZiguratIP home. This is the
# one step that needs a ZiguratIP checkout, and it writes only into that home's
# object directory -- which is where a Parsi object is supposed to go.

schema:
	ZIGURATIP="$(ZIGURATIP)" ZIGURATIP_HOME="$(ZIGURATIP_HOME)" sh parsi/build.sh

# ---- the agent's index -------------------------------------------------------
# tools/cocolint reads this repository rather than being told about it: the
# reserved-name blocklist is EXTRACTED from lib/, modules/ and library/, and
# the dialect card's citations are CHECKED against the lines they name. Both
# are cocolog now -- there is no Python left in tools/cocolint -- so both
# need a built binary, which is why they are separate targets rather than
# part of `all'.
#
# `index' regenerates blocklist.json, surface.jsonl, exemplars.jsonl and
# capabilities.json -- all gitignored, all remade in seconds. `dialect-check'
# proves every citation in traps.jsonl still points at the code it claims,
# which is the thing that rots. `lint' lints the files you name, and with
# none named it lints what changed -- the working tree against HEAD, staged,
# unstaged and untracked:
#
#     make lint FILES="myprogram.pl"
#     make lint

index:
	sh tools/cocolint/tool.sh build
	sh tools/cocolint/tool.sh index

dialect-check:
	sh tools/cocolint/tool.sh card --check

lint: index
	@sh tools/cocolint/lint.sh $(if $(strip $(FILES)),$(FILES),--auto)

# ---- tests -------------------------------------------------------------------

# THE RUNNER IS A COCOLOG SCRIPT, test/run.pl, and it stands on two of the
# dependency-free modules -- library(process) for the children and
# library(text) for the pins -- so they are built here when they are not,
# the way `make modules' builds them. Everything else about the suite is in
# test/run.pl's header.
test: all $(BUILD)/probe
	@for m in process text; do \
	  [ -f library/$$m.so ] || CICILI="$(CICILI)" ZIGURATIP="$(ZIGURATIP)" sh modules/$$m/build.sh >/dev/null 2>&1 \
	    || { echo "cocolog: library/$$m.so would not build -- sh modules/$$m/build.sh"; exit 1; }; \
	done
	CICILI="$(CICILI)" ZIGURATIP="$(ZIGURATIP)" ./cocolog -s test/run.pl

# ---- Docker: two images, every time ------------------------------------------
# The owner's rule: a Docker build makes BOTH images -- cocolog with no optional
# part, and cocolog with ray, torch and numpy (WITH_RAY=1 WITH_TORCH=1
# WITH_NUMPY=1: torch's pip brings Python into that image anyway, so numpy,
# which embeds it, costs it only NumPy; the Dockerfile says what each brings). `docker-save' writes each as a compressed file with
# its checksum into $(DIST), for `docker load' on another machine; an image is
# built for this machine's architecture, and the file is named for it.
VERSION     := $(shell grep -o 'return "[0-9.]*"' cocolog.cicili | head -1 | grep -o '[0-9.][0-9.]*')
DOCKER_ARCH := $(shell uname -m | sed 's/x86_64/amd64/; s/aarch64/arm64/')
DIST        ?= dist

docker:
	docker build -t cocolog:$(VERSION) -t cocolog:latest .
	docker build --build-arg WITH_RAY=1 --build-arg WITH_TORCH=1 --build-arg WITH_NUMPY=1 \
	  -t cocolog:$(VERSION)-ray-torch-numpy -t cocolog:ray-torch-numpy .

docker-save: docker
	mkdir -p $(DIST)
	docker save cocolog:$(VERSION) cocolog:latest \
	  | gzip -9 > $(DIST)/cocolog-$(VERSION)-docker-$(DOCKER_ARCH).tar.gz
	docker save cocolog:$(VERSION)-ray-torch-numpy cocolog:ray-torch-numpy \
	  | gzip -9 > $(DIST)/cocolog-$(VERSION)-ray-torch-numpy-docker-$(DOCKER_ARCH).tar.gz
	cd $(DIST) && { command -v sha256sum >/dev/null 2>&1 && sha256sum *.tar.gz || shasum -a 256 *.tar.gz; } > SHA256SUMS
	ls -l $(DIST)

clean:
	rm -rf $(BUILD) cocolog cocolog.c *.o *.lo .libs libcocolog.so libcocolog.dylib libcocolog.a
	rm -rf modules/torch/coco-torch.cpp modules/torch/*.o modules/torch/*.lo modules/torch/.libs \
	  modules/tcp/tcp.c modules/tcp/sdk.cicili modules/curl/curl.c modules/curl/sdk.cicili \
  modules/ray/ray.c modules/ray/sdk.cicili \
	  modules/regex/regex.c modules/regex/sdk.cicili \
	  library/*.so
	rm -rf embed/embed.cpp embed/*.o embed/*.lo embed/.libs embed/ce_smoke embed/smoke.o
	rm -rf modules/bigint/coco-bigint.cpp modules/bigint/*.o modules/bigint/*.lo modules/bigint/.libs modules/bigint/zigheaders
	rm -f embed/Core embed/StreamIO embed/mvccs-lib.cicili embed/generated embed/ziglib
	rm -f test/*.c test/*.o test/*.lo test/cocolog_*_test
	rm -rf test/.libs

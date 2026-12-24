/* tls.c -- TLS for BOTH C clients, and nothing else.
 *
 * WHY IT IS A SEPARATE FILE. zigurat.c and zeytun.c both say they are
 * libc and the sockets API and nothing else, and that stays true: this is
 * the only translation unit in client/ that knows OpenSSL exists, and
 * both reach it through six functions that hand back an opaque pointer.
 * A build without OpenSSL compiles the stub half below and `--tls' and
 * `--https' then say so by name rather than failing to link.
 *
 * ONE FILE FOR TWO PROTOCOLS, because a handshake is a handshake. The
 * binary protocol on 2160 and Zeytun's HTTP on 2190 differ in what they
 * send afterwards and in nothing before it -- ZiguratIP's own
 * `SERVER/TLS_MODE' and `HTTP/TLS_MODE' are the same switch on two
 * ports. A second copy here would be a second place to forget the
 * hostname check.
 *
 * BY CERTIFICATE IT IS A CLIENT ONLY. The one accept here is the standby's
 * (4.7.0, `coco_client_wire_*' at the end), whose two ends hold one secret and
 * no certificate; library(tls) is the module for a cocolog that LISTENS, and its names
 * are `coco_tls_*' -- which is why these are `coco_client_tls_*'. Both
 * live in one process when a cocolog serves and queries at once, and two
 * `coco_tls_close' would be one symbol.
 *
 * WHAT IT VERIFIES, BY DEFAULT AND WITHOUT ASKING: the chain, against
 * the system store or a named CA, AND THE HOSTNAME. The second is the
 * one a hand-rolled client forgets: a certificate that is valid for
 * somebody else is exactly what a man in the middle presents, and
 * OpenSSL will not check the name unless it is told to.
 * X509_VERIFY_PARAM_set1_host is that instruction.
 *
 * SNI IS SET TOO, and for Cloudflare it is not optional: an edge serving
 * many names decides which certificate to present from the name in the
 * ClientHello, and one that gets no SNI answers with whatever it
 * defaults to -- which then fails the hostname check that was just
 * described, confusingly.
 */

#include "zeytun.h"

#include <string.h>
#include <stdio.h>
#include <errno.h>

#ifdef COCO_ZT_TLS

#include <openssl/ssl.h>
#include <openssl/err.h>
#include <openssl/x509v3.h>
#include <openssl/hmac.h>
#include <openssl/crypto.h>
#include <sys/types.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <time.h>
#include <unistd.h>

#ifndef MSG_NOSIGNAL
#define MSG_NOSIGNAL 0
#endif

/* ---- the socket under both ------------------------------------------------
 *
 * A WRITE TO A PEER THAT IS GONE IS AN ERROR AND NOT A SIGNAL (4.7.0).
 * SSL_set_fd's BIO writes with write(2), which raises SIGPIPE there: through
 * 4.6.0 a server that ended under a `--tls' client ended the client too, with
 * no word. This one sends as the plain connections do. A read waits until
 * *UNTIL where there is one (`coco_client_wire_open'), and as long as the
 * socket does where there is none. */
struct quiet { int fd; const long long *until; };

static long long tls_now_ms(void)
{
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (long long) t.tv_sec * 1000LL + t.tv_nsec / 1000000;
}

static int quiet_write(BIO *b, const char *p, int n)
{
  struct quiet *q = (struct quiet *) BIO_get_data(b);
  int k;
  do k = (int) send(q->fd, p, (size_t) n, MSG_NOSIGNAL); while (k < 0 && errno == EINTR);
  return k;
}

static int quiet_read(BIO *b, char *p, int n)
{
  struct quiet *q = (struct quiet *) BIO_get_data(b);
  int k;
  if (q->until != NULL && *q->until != 0) {
    struct pollfd w;
    int r;
    do {
      long long left = *q->until - tls_now_ms();
      w.fd = q->fd; w.events = POLLIN; w.revents = 0;
      r = left <= 0 ? 0 : poll(&w, 1, left > 2000000000LL ? 2000000000 : (int) left);
    } while (r < 0 && errno == EINTR);
    if (r <= 0) { errno = ETIMEDOUT; return -1; }
  }
  do k = (int) recv(q->fd, p, (size_t) n, 0); while (k < 0 && errno == EINTR);
  return k;
}

static long quiet_ctrl(BIO *b, int cmd, long a, void *p)
{ (void) b; (void) a; (void) p; return cmd == BIO_CTRL_FLUSH ? 1 : 0; }

static int quiet_new(BIO *b) { BIO_set_init(b, 1); return 1; }

static int quiet_free(BIO *b)
{ if (b != NULL) { free(BIO_get_data(b)); BIO_set_data(b, NULL); } return 1; }

static BIO_METHOD *quiet_method;
static pthread_once_t quiet_once = PTHREAD_ONCE_INIT;

static void quiet_make(void)
{
  BIO_METHOD *m = BIO_meth_new(BIO_TYPE_SOURCE_SINK | BIO_get_new_index(), "cocolog socket");
  if (m == NULL) return;
  BIO_meth_set_write(m, quiet_write);
  BIO_meth_set_read(m, quiet_read);
  BIO_meth_set_ctrl(m, quiet_ctrl);
  BIO_meth_set_create(m, quiet_new);
  BIO_meth_set_destroy(m, quiet_free);
  quiet_method = m;
}

/* SSL over FD by it; 1, or 0 for no memory */
static int quiet_on(SSL *ssl, int fd, const long long *until)
{
  struct quiet *q;
  BIO *b;
  pthread_once(&quiet_once, quiet_make);
  if (quiet_method == NULL) return 0;
  q = (struct quiet *) calloc(1, sizeof *q);
  if (q == NULL) return 0;
  b = BIO_new(quiet_method);
  if (b == NULL) { free(q); return 0; }
  q->fd = fd;
  q->until = until;
  BIO_set_data(b, q);
  SSL_set_bio(ssl, b, b);
  return 1;
}

struct zt_tls {
  SSL_CTX *ctx;
  SSL     *ssl;
  /* WHY THE LAST READ OR WRITE STOPPED, when TLS knows and the socket
   * does not. This is the field that makes a refused CLIENT certificate
   * legible: under TLS 1.3 the server does not look at what the client
   * sent -- or did not send -- until after the client is finished
   * talking, so `SSL_connect' SUCCEEDS and the refusal arrives as an
   * alert on the next read. Without this the caller has `read failed'
   * and an errno; with it, "tlsv13 alert certificate required". */
  char     why[256];
};

static void ssl_why(char *err, size_t cap, const char *what)
{
  unsigned long e = ERR_get_error();
  char buf[256];
  if (e) {
    ERR_error_string_n(e, buf, sizeof buf);
    snprintf(err, cap, "%s: %s", what, buf);
  } else {
    snprintf(err, cap, "%s", what);
  }
}

int coco_client_tls_available(void) { return 1; }

void *coco_client_tls_open(int fd, const char *host, const coco_tls_options *o,
                  char *err, size_t errcap)
{
  struct zt_tls *t = NULL;

  t = (struct zt_tls *) calloc(1, sizeof *t);
  if (t == NULL) { snprintf(err, errcap, "out of memory"); return NULL; }

  t->ctx = SSL_CTX_new(TLS_client_method());
  if (t->ctx == NULL) { ssl_why(err, errcap, "cannot make a TLS context"); goto bad; }

  /* Nothing below TLS 1.2. The versions under it are broken in ways that
   * have names, and an edge worth talking to has not offered them for
   * years. */
  SSL_CTX_set_min_proto_version(t->ctx, TLS1_2_VERSION);

  if (o->cacert != NULL || o->capath != NULL) {
    if (SSL_CTX_load_verify_locations(t->ctx, o->cacert, o->capath) != 1) {
      ssl_why(err, errcap, "cannot read the authority"); goto bad;
    }
  } else if (SSL_CTX_set_default_verify_paths(t->ctx) != 1) {
    ssl_why(err, errcap, "cannot read the system authorities"); goto bad;
  }

  /* A CLIENT CERTIFICATE IS OPTIONAL and asked for only when both halves
   * are named -- a certificate without its key is a configuration
   * mistake worth reporting rather than half-applying. */
  if (o->cert != NULL && o->key != NULL) {
    if (SSL_CTX_use_certificate_file(t->ctx, o->cert, SSL_FILETYPE_PEM) != 1 &&
        SSL_CTX_use_certificate_file(t->ctx, o->cert, SSL_FILETYPE_ASN1) != 1) {
      ssl_why(err, errcap, "cannot read this end's certificate"); goto bad;
    }
    if (o->key_pass != NULL) {
      SSL_CTX_set_default_passwd_cb_userdata(t->ctx, (void *) o->key_pass);
    }
    if (SSL_CTX_use_PrivateKey_file(t->ctx, o->key, SSL_FILETYPE_PEM) != 1 &&
        SSL_CTX_use_PrivateKey_file(t->ctx, o->key, SSL_FILETYPE_ASN1) != 1) {
      ssl_why(err, errcap, "cannot read this end's private key"); goto bad;
    }
    if (SSL_CTX_check_private_key(t->ctx) != 1) {
      snprintf(err, errcap, "this end's private key does not belong to its certificate");
      goto bad;
    }
  } else if (o->cert != NULL || o->key != NULL) {
    snprintf(err, errcap, "a client certificate needs both --cert and --key");
    goto bad;
  }

  t->ssl = SSL_new(t->ctx);
  if (t->ssl == NULL) { ssl_why(err, errcap, "cannot make a TLS connection"); goto bad; }

  /* SNI, and the hostname check. Both take the SAME name, which is the
   * property that makes them one decision rather than two. */
  SSL_set_tlsext_host_name(t->ssl, host);

  if (!o->insecure) {
    X509_VERIFY_PARAM *p = SSL_get0_param(t->ssl);
    X509_VERIFY_PARAM_set_hostflags(p, X509_CHECK_FLAG_NO_PARTIAL_WILDCARDS);
    if (X509_VERIFY_PARAM_set1_host(p, host, 0) != 1) {
      snprintf(err, errcap, "cannot check the name %s", host);
      goto bad;
    }
    SSL_set_verify(t->ssl, SSL_VERIFY_PEER, NULL);
  }

  if (!quiet_on(t->ssl, fd, NULL)) { ssl_why(err, errcap, "cannot use the socket"); goto bad; }

  if (SSL_connect(t->ssl) != 1) {
    /* THE VERIFICATION RESULT IS THE USEFUL HALF of a failed handshake:
     * "certificate verify failed" says nothing about WHICH check, and
     * "self-signed certificate in certificate chain" says everything. */
    long v = SSL_get_verify_result(t->ssl);
    if (v != X509_V_OK) {
      snprintf(err, errcap, "the server's certificate was refused: %s",
               X509_verify_cert_error_string(v));
    } else {
      ssl_why(err, errcap, "the handshake failed");
    }
    goto bad;
  }

  return t;

bad:
  if (t != NULL) {
    if (t->ssl != NULL) SSL_free(t->ssl);
    if (t->ctx != NULL) SSL_CTX_free(t->ctx);
    free(t);
  }
  return NULL;
}

/* Records why an SSL call stopped, in the handle, for the caller to ask
 * about afterwards. A clean shutdown leaves the field EMPTY: there is
 * nothing wrong with the far end having finished. */
static void tls_note(struct zt_tls *t, int k)
{
  int e = SSL_get_error(t->ssl, k);
  t->why[0] = '\0';
  if (e == SSL_ERROR_ZERO_RETURN) return;
  if (e == SSL_ERROR_SSL) {
    unsigned long q = ERR_get_error();
    if (q) {
      const char *r = ERR_reason_error_string(q);
      if (r == NULL) r = "the TLS session failed";
      /* THE ONE ALERT WORTH A SENTENCE OF ITS OWN. A server whose
       * `TLS_CLIENT_AUTH' is REQUIRED and a client with no certificate
       * is a configuration mismatch with an exact remedy, and the bare
       * alert names the problem without naming the two flags that fix
       * it. Every other alert is left in OpenSSL's words. */
      if (strstr(r, "certificate required") != NULL)
        snprintf(t->why, sizeof t->why,
                 "%s -- this server wants a client certificate: --cert and --key", r);
      else
        snprintf(t->why, sizeof t->why, "%s", r);
      return;
    }
  }
  if (e == SSL_ERROR_SYSCALL && errno != 0) {
    snprintf(t->why, sizeof t->why, "%s", strerror(errno));
    return;
  }
  if (e != SSL_ERROR_NONE) {
    snprintf(t->why, sizeof t->why, "the TLS session ended unexpectedly");
  }
}

long coco_client_tls_send(void *handle, const void *buf, size_t n)
{
  struct zt_tls *t = (struct zt_tls *) handle;
  int k = SSL_write(t->ssl, buf, (int) n);
  if (k > 0) return (long) k;
  tls_note(t, k);
  return -1;
}

long coco_client_tls_recv(void *handle, void *buf, size_t n)
{
  struct zt_tls *t = (struct zt_tls *) handle;
  int k = SSL_read(t->ssl, buf, (int) n);
  if (k > 0) return (long) k;
  tls_note(t, k);
  /* A clean close and a broken one both end the read. The caller has
   * Content-Length and does not need to tell them apart; what it must
   * not do is treat either as more bytes. `coco_client_tls_why' is where
   * a caller that DOES care goes to ask. */
  return 0;
}

int coco_client_tls_why(void *handle, char *buf, size_t cap)
{
  struct zt_tls *t = (struct zt_tls *) handle;
  if (t == NULL || t->why[0] == '\0' || cap == 0) return 0;
  snprintf(buf, cap, "%s", t->why);
  return 1;
}

void coco_client_tls_close(void *handle)
{
  struct zt_tls *t = (struct zt_tls *) handle;
  if (t == NULL) return;
  if (t->ssl != NULL) { SSL_shutdown(t->ssl); SSL_free(t->ssl); }
  if (t->ctx != NULL) SSL_CTX_free(t->ctx);
  free(t);
}

/* ---- the standby's wire (4.7.0) --------------------------------------------
 *
 * ONE SECRET, HELD BY BOTH ENDS, AND NOTHING ELSE. TLS 1.3 with an external
 * pre-shared key proves to each that the other holds it, and draws keys of the
 * connection's own from a Diffie-Hellman exchange beside it, so that a secret
 * that leaks later opens no connection that is over. No certificate, no
 * authority, nothing negotiated.
 *
 * TWO CHECKS SAY THE PEER USED THE SECRET, and each alone would do. OpenSSL's
 * client goes on with a CERTIFICATE where the server picks one over the key,
 * and SSL_VERIFY_NONE, its default, believes any: a false standby was sent the
 * whole store that way in the prototype. So the client verifies, with no
 * authority named, which refuses every certificate; and both ends ask
 * SSL_session_reused, which only the key makes 1. (SSL_VERIFY_PEER on the
 * server's end refuses every good peer: `session id context uninitialized'.)
 *
 * THE SECRET IS A FILE, read at each connection, its name and never its text
 * in the store and on the command line: a variable's text is in
 * /proc/PID/environ and in every child of shell/1. Who sees the wire can try
 * guesses against the greeting, so it is random and long, and no pass phrase:
 * `openssl rand -hex 32'. */
#if OPENSSL_VERSION_NUMBER >= 0x10101000L && !defined OPENSSL_NO_PSK

static const char wire_id[] = "cocolog standby 1";

struct wire {
  SSL_CTX *ctx;
  SSL     *ssl;
  unsigned char psk[32];
};

/* the secret in PATH into OUT (CAP): its bytes, a last newline off; -1 with ERR */
static long wire_secret(const char *path, unsigned char *out, size_t cap, char *err, size_t ecap)
{
  struct stat st;
  ssize_t k;
  size_t n = 0;
  int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
  if (fd < 0) {
    snprintf(err, ecap, "the secret in %s cannot be read: %s", path, strerror(errno));
    return -1;
  }
  if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) {
    snprintf(err, ecap, "the secret in %s is no file", path);
    goto bad;
  }
  if ((st.st_mode & 077) != 0) {
    snprintf(err, ecap, "the secret in %s is open to others: chmod 600 it", path);
    goto bad;
  }
  if (st.st_uid != geteuid() && st.st_uid != 0) {
    snprintf(err, ecap, "the secret in %s is another user's", path);
    goto bad;
  }
  while (n < cap && (k = read(fd, out + n, cap - n)) != 0) {
    if (k < 0) {
      if (errno == EINTR) continue;
      snprintf(err, ecap, "the secret in %s cannot be read: %s", path, strerror(errno));
      goto bad;
    }
    n += (size_t) k;
  }
  close(fd);
  fd = -1;
  if (n == cap) {
    snprintf(err, ecap, "the secret in %s is longer than %lu bytes", path, (unsigned long) cap - 1);
    goto bad;
  }
  if (n > 0 && out[n - 1] == '\n') n--;
  if (n > 0 && out[n - 1] == '\r') n--;
  if (n < 32) {
    snprintf(err, ecap, "the secret in %s is %lu bytes, and 32 at least are wanted: `openssl rand -hex 32' makes one",
             path, (unsigned long) n);
    goto bad;
  }
  return (long) n;
bad:
  if (fd >= 0) close(fd);
  OPENSSL_cleanse(out, cap);
  return -1;
}

int coco_client_wire_check(const char *secret, char *err, size_t cap)
{
  unsigned char buf[4096];
  long n = wire_secret(secret, buf, sizeof buf, err, cap);
  OPENSSL_cleanse(buf, sizeof buf);
  return n >= 0;
}

static unsigned wire_client(SSL *s, const char *hint, char *id, unsigned idcap,
                            unsigned char *psk, unsigned pcap)
{
  struct wire *w = (struct wire *) SSL_get_app_data(s);
  (void) hint;
  if (idcap < sizeof wire_id || pcap < 32) return 0;
  memcpy(id, wire_id, sizeof wire_id);
  memcpy(psk, w->psk, 32);
  return 32;
}

static unsigned wire_server(SSL *s, const char *id, unsigned char *psk, unsigned pcap)
{
  struct wire *w = (struct wire *) SSL_get_app_data(s);
  if (pcap < 32 || id == NULL || strcmp(id, wire_id) != 0) return 0;
  memcpy(psk, w->psk, 32);
  return 32;
}

void coco_client_wire_close(void *handle)
{
  struct wire *w = (struct wire *) handle;
  if (w == NULL) return;
  /* no SSL_shutdown: each frame carries its length, and a peer that is gone
   * is not waited for */
  if (w->ssl != NULL) SSL_free(w->ssl);
  if (w->ctx != NULL) SSL_CTX_free(w->ctx);
  OPENSSL_cleanse(w, sizeof *w);
  free(w);
}

/* why the handshake did not come about, in words that say what to look at */
static void wire_why(int server, int e, const char *secret, char *err, size_t cap)
{
  unsigned long q = ERR_peek_error();
  int r = q ? ERR_GET_REASON(q) : 0;
  if (q == 0 && errno == ETIMEDOUT)
    snprintf(err, cap, "%s", server ? "said nothing for too long" : "did not answer the handshake");
  else if (q == 0 || (e == SSL_ERROR_SYSCALL && errno != 0)
#ifdef SSL_R_UNEXPECTED_EOF_WHILE_READING
           || r == SSL_R_UNEXPECTED_EOF_WHILE_READING
#endif
          )
    snprintf(err, cap, "%s", server ? "hung up in the handshake" : "holds no secret, or hung up");
  else if (r == SSL_R_BINDER_DOES_NOT_VERIFY || r == SSL_R_TLSV1_ALERT_DECRYPT_ERROR
           || r == SSL_R_SSLV3_ALERT_HANDSHAKE_FAILURE
           || r == SSL_R_SSLV3_ALERT_ILLEGAL_PARAMETER
           || r == SSL_R_CERTIFICATE_VERIFY_FAILED)
    snprintf(err, cap, "holds another secret than the one in %s, or none", secret);
  else {
    const char *t = ERR_reason_error_string(q);
    snprintf(err, cap, "made no connection by the secret in %s: %s", secret, t ? t : "the handshake failed");
  }
}

void *coco_client_wire_open(int fd, int server, const char *secret,
                            const long long *until, char *err, size_t cap)
{
  struct wire *w = (struct wire *) calloc(1, sizeof *w);
  unsigned char buf[4096];
  unsigned len = 32;
  long n;
  int k;
  if (w == NULL) { snprintf(err, cap, "out of memory"); return NULL; }
  n = wire_secret(secret, buf, sizeof buf, err, cap);
  if (n < 0) { free(w); return NULL; }
  /* the queue is the thread's, and library(tls) and library(x509) use it too */
  ERR_clear_error();
  if (HMAC(EVP_sha256(), buf, (int) n, (const unsigned char *) wire_id, sizeof wire_id - 1,
           w->psk, &len) == NULL) goto bad;
  OPENSSL_cleanse(buf, sizeof buf);
  w->ctx = SSL_CTX_new(server ? TLS_server_method() : TLS_client_method());
  if (w->ctx == NULL
      || SSL_CTX_set_min_proto_version(w->ctx, TLS1_3_VERSION) != 1
      || SSL_CTX_set_ciphersuites(w->ctx, "TLS_AES_128_GCM_SHA256") != 1
      || SSL_CTX_set_num_tickets(w->ctx, 0) != 1) goto bad;
  SSL_CTX_set_session_cache_mode(w->ctx, SSL_SESS_CACHE_OFF);
  if (server) SSL_CTX_set_psk_server_callback(w->ctx, wire_server);
  else {
    SSL_CTX_set_psk_client_callback(w->ctx, wire_client);
    SSL_CTX_set_verify(w->ctx, SSL_VERIFY_PEER, NULL);
  }
  w->ssl = SSL_new(w->ctx);
  if (w->ssl == NULL) goto bad;
  SSL_set_app_data(w->ssl, w);
  if (!quiet_on(w->ssl, fd, until)) goto bad;
  errno = 0;
  k = server ? SSL_accept(w->ssl) : SSL_connect(w->ssl);
  if (k != 1) {
    wire_why(server, SSL_get_error(w->ssl, k), secret, err, cap);
    goto out;
  }
  if (!SSL_session_reused(w->ssl)) {
    snprintf(err, cap, "holds another secret than the one in %s, or none", secret);
    goto out;
  }
  OPENSSL_cleanse(w->psk, sizeof w->psk);
  return w;
bad:
  OPENSSL_cleanse(buf, sizeof buf);
  ssl_why(err, cap, "cannot make the wire's TLS");
out:
  ERR_clear_error();
  coco_client_wire_close(w);
  return NULL;
}

/* A whole store may be more than an int counts, which is what OpenSSL takes */
int coco_client_wire_send(void *handle, const void *buf, size_t n)
{
  struct wire *w = (struct wire *) handle;
  const char *b = (const char *) buf;
  while (n > 0) {
    int c = n > (size_t) (1 << 30) ? 1 << 30 : (int) n, k;
    ERR_clear_error();
    k = SSL_write(w->ssl, b, c);
    if (k <= 0) return 0;
    b += k;
    n -= (size_t) k;
  }
  return 1;
}

int coco_client_wire_recv(void *handle, void *buf, size_t n)
{
  struct wire *w = (struct wire *) handle;
  char *b = (char *) buf;
  while (n > 0) {
    int c = n > (size_t) (1 << 30) ? 1 << 30 : (int) n, k;
    ERR_clear_error();
    k = SSL_read(w->ssl, b, c);
    if (k <= 0) return 0;
    b += k;
    n -= (size_t) k;
  }
  return 1;
}

#else  /* an OpenSSL with no external key */
#define COCO_WIRE_STUB "this cocolog's TLS library has no pre-shared keys, which --secret needs (OpenSSL 1.1.1 or later)"
#endif

#else  /* no OpenSSL at build time */

#define COCO_WIRE_STUB "this cocolog was built without TLS, which --secret needs -- rebuild where OpenSSL headers are present"

/* THE STUB IS NOT AN ERROR PATH, it is the honest answer to a build that
 * had no OpenSSL. `--https' reports it by name; everything else in the
 * client is unaffected, and zeytun.c still knows nothing about TLS. */

int coco_client_tls_available(void) { return 0; }

void *coco_client_tls_open(int fd, const char *host, const coco_tls_options *o,
                  char *err, size_t errcap)
{
  (void) fd; (void) host; (void) o;
  snprintf(err, errcap,
           "this cocolog was built without TLS -- rebuild where OpenSSL headers are present");
  return NULL;
}

long coco_client_tls_send(void *h, const void *b, size_t n) { (void)h; (void)b; (void)n; return -1; }
long coco_client_tls_recv(void *h, void *b, size_t n)       { (void)h; (void)b; (void)n; return 0; }
void coco_client_tls_close(void *h)                          { (void)h; }
int  coco_client_tls_why(void *h, char *b, size_t c)         { (void)h; (void)b; (void)c; return 0; }

#endif

#ifdef COCO_WIRE_STUB
int coco_client_wire_check(const char *secret, char *err, size_t cap)
{ (void) secret; snprintf(err, cap, "%s", COCO_WIRE_STUB); return 0; }
void *coco_client_wire_open(int fd, int server, const char *secret,
                            const long long *until, char *err, size_t cap)
{
  (void) fd; (void) server; (void) secret; (void) until;
  snprintf(err, cap, "%s", COCO_WIRE_STUB);
  return NULL;
}
int  coco_client_wire_send(void *h, const void *b, size_t n) { (void)h; (void)b; (void)n; return 0; }
int  coco_client_wire_recv(void *h, void *b, size_t n)       { (void)h; (void)b; (void)n; return 0; }
void coco_client_wire_close(void *h)                         { (void)h; }
#endif

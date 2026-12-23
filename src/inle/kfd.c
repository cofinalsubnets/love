// src/inle/kfd.c -- the fd table: each fd's row of methods, the reads, writes and waits love's
// io makes through them, pipes and ptys, and dup
#include "kmain.h"
#include "asmops.h"                    // the privileged instructions, both spellings
#include <errno.h>      // the E numbers only: no errno variable down here
// static: the console is how an allocation failure is said. err has its own fd, so out
// can ride a pipe while a scare stays here
static struct k_source k_boot[] = {
  [0] = { .readn = kb_readn,    .ready = kb_ready    },
  [1] = { .putc = serial_putc1, .flush = serial_flush },
  [2] = { .putc = serial_putc1, .flush = serial_flush }, };
struct k_source *k_sources = k_boot;
int k_sources_n = (int) countof(k_boot);


// fd's row, doubling the table first (no realloc down here; the boot table is never freed).
// NULL must be read; the ceiling keeps the doubling inside an int
#define k_fd_most (1 << 16)
struct k_source *k_source_open(int fd) {
 if (fd < 0 || fd >= k_fd_most) return NULL;
 if (fd >= k_sources_n) {
  int m = k_sources_n;
  while (m <= fd) m *= 2;
  if (m > k_fd_most) m = k_fd_most;
  struct k_source *t = k_grab((uintptr_t) m * sizeof *t);
  if (!t) return NULL;
  for (int i = 0; i < m; i++)
    t[i] = i < k_sources_n ? k_sources[i] : (struct k_source) {0};
  if (k_sources != k_boot) k_drop(k_sources);
  k_sources = t, k_sources_n = m; }
 return &k_sources[fd]; }

// a task wears (i o e) real ports (prel's wear) and io_route swaps them in, so io_fd is the row


// the bell: rung by whatever may let a waiting process go on (a byte moved, a row closed, a key,
// a process's change); its rows read ready while a ring is unheard by the pump
static uint32_t volatile k_bell_n, k_bell_heard;
void k_bell(void) { k_bell_n++; }
void k_bell_hear(void) { k_bell_heard = k_bell_n; }

// on a resolved fd: the syscall door and the raw-fd lanes skip the seat. the port protocol:
// >0 landed, 0 busy, -1 gone
intptr_t k_row_read(int fd, unsigned char *dst, uintptr_t n) {
 struct k_source *s = k_source(fd);
 if (!s || !s->readn) return -1;
 intptr_t r = s->readn(fd, dst, n);
 if (r > 0) k_bell();                                   // room made for a writer
 return r; }

static intptr_t k_row_write(int fd, unsigned char const *src, uintptr_t n) {
 struct k_source *s = k_source(fd);
 if (!s) return (intptr_t) n;
 intptr_t r = (intptr_t) n;
 if (s->writen) r = s->writen(fd, src, n);
 else if (s->putc) for (uintptr_t k = 0; k < n; k++) s->putc(fd, src[k]);
 if (r > 0) k_bell();                                   // a byte landed: a reader may go on
 return r; }

// sys.c's posix door: read(2) says end with 0, the rows with -1
long k_fd_write(int fd, void const *b, long n) { return
 n < 0 ? -22 : k_fs_rdonly(fd) ? -9
       : (long) k_row_write(fd, (unsigned char const *) b, (uintptr_t) n); }

long k_fd_read(int fd, void *b, long n) {
 if (n < 0) return -22;
 struct k_source *s = k_source(fd);
 if (s && s->close == k_dir_close) return -21;          // EISDIR: a directory reads via getdents
 intptr_t r = k_row_read(fd, (unsigned char *) b, (uintptr_t) n);
 return r < 0 ? 0 : (long) r; }

// the kernel's own read and write (fd.c's, through moonlibc): never blocking, a busy row is
// EAGAIN. a written row with a flush (the console) shows it at once
long k_fd_readk(int fd, void *b, long n) {
 if (n <= 0) return n < 0 ? -22 : 0;
 struct k_source *s = k_source(fd);
 if (s && s->close == k_dir_close) return -21;
 intptr_t r = k_row_read(fd, (unsigned char *) b, (uintptr_t) n);
 return r > 0 ? (long) r : r ? 0 : -EAGAIN; }

long k_fd_writek(int fd, void const *b, long n) {
 if (n < 0) return -22;
 if (k_fs_rdonly(fd)) return -9;                        // EBADF: opened for reading
 intptr_t r = k_row_write(fd, (unsigned char const *) b, (uintptr_t) n);
 struct k_source *s = k_source(fd);
 if (r > 0 && s && s->flush) s->flush(fd);
 return r > 0 || !n ? (long) r : r ? -EIO : -EAGAIN; }

// the boot rows have no close
void k_row_close(int fd) {
 struct k_source *s = k_source(fd);
 k_bell();
 if (s && s->close) s->close(fd); }

long k_fd_close(int fd) {
 if (!k_row_live(fd)) return -9;                        // EBADF
 k_row_close(fd);
 return 0; }

// a row that can take a byte always can: out is always ready
bool k_row_ready(int fd, int events) {
 if (fd < 0) return true;
 if (events != wait_in) return true;
 struct k_source *s = k_source(fd);
 return s && s->ready && s->ready(fd); }

// a file always reads
bool k_fd_blocks(int fd) {
 struct k_source *s = k_source(fd);
 return s && s->ready && !s->ready(fd); }

// a seat with no timer interrupt (wasm) catches kticks up here
__attribute__((weak)) void k_tick_sync(void) { }

// a frame before the machine stops, or an idle screen holds half a cursor blink
static void k_park(void) {
  if (!kkb.hold) fbdraw();
  k_horn_poll();
  k_wait();
  k_tick_sync(); }

// ms since the epoch, for deadlines, (clock t) and mtimes; with no date in kboot, since boot
uintptr_t k_clock_ms(void) {
  k_tick_sync();
  return (uintptr_t) (kboot.date * 1000 + kticks * k_tick_ms); }
uintptr_t k_boot_ms(void) { return k_tick_sync(), (uintptr_t) (kticks * k_tick_ms); }   // ms since boot

// a seat that sleeps finer than the tick (wasm) answers true; metal rounds up
__attribute__((weak)) bool k_nap(uintptr_t ms) { return (void) ms, false; }

// the kernel's own poll (sys.c's ppoll): ms 0 is forever unless once, which only asks. none
// asked is a sleep -> how many are ready
long k_poll(struct wait_fd *fds, long n, uintptr_t ms, bool once) {
  if (n <= 0 && once) return 0;
  if (n <= 0 && ms && ms < k_tick_ms && k_nap(ms)) return 0;
  uintptr_t deadline = 0;
  for (int pass = 0;; pass++) {
    long any = 0;
    for (long i = 0; i < n; i++) {
      int r = k_row_ready(fds[i].fd, fds[i].events);
      fds[i].revents = r ? fds[i].events : 0;
      any += r; }
    if (any || once) return any;
    if (!pass) k_tick_sync(), deadline = kticks + k_ticks_for(ms);   // the clock only for a wait
    if (ms && kticks >= deadline) return 0;
    k_park(); } }

// the lowest free row at or past floor (F_DUPFD's, else 0): POSIX's rule, which scripts lean on
static int k_fd_free_at(int at) {
  int lo = at > (int) countof(k_boot) ? at : (int) countof(k_boot);
  for (int i = lo; i < k_sources_n; i++)
    if (!k_row_live(i)) return i;
  return k_sources_n > lo ? k_sources_n : lo; }
int k_fd_free(void) { return k_fd_free_at(0); }

// pipes: a k_source pair over one heap queue (kmain.h)
static struct k_pipe *k_pipe_of(int fd) {
  struct k_source *s = k_source(fd);
  return s ? s->state : NULL; }

// the pipe's and the pty's: up to n out (0 empty), n in (-1 when memory refuses)
static intptr_t q_get(struct k_pipe *p, unsigned char *dst, uintptr_t n) {
  uintptr_t a = p->wp - p->rp;
  if (!a) return 0;
  if (a > n) a = n;
  memcpy(dst, p->buf + p->rp, a);
  p->rp += a;
  if (p->rp == p->wp) p->rp = p->wp = 0;        // drained: the queue restarts at the front
  return (intptr_t) a; }

static intptr_t q_put(struct k_pipe *p, unsigned char const *src, uintptr_t n) {
  if (n > (uintptr_t) INTPTR_MAX - p->wp) return -1;   // the doubling below stays in range
  if (p->wp + n > p->cap) {
    if (p->rp) {                                // compact before growing
      memmove(p->buf, p->buf + p->rp, p->wp - p->rp);
      p->wp -= p->rp, p->rp = 0; }
    if (p->wp + n > p->cap) {
      uintptr_t cap = p->cap ? p->cap : 4096;
      while (cap < p->wp + n) cap *= 2;
      unsigned char *b = k_grab(cap);
      if (!b) return -1;                        // memory refusing, said out loud
      if (p->wp) memcpy(b, p->buf, p->wp);
      k_drop(p->buf);
      p->buf = b, p->cap = cap; } }
  memcpy(p->buf + p->wp, src, n);
  p->wp += n;
  return (intptr_t) n; }

// a queue's read: its bytes, else 0 (park) while a writer holds the other end, -1 (the end) after
static intptr_t q_read(struct k_pipe *q, int writers, unsigned char *dst, uintptr_t n) {
  return q->wp > q->rp ? q_get(q, dst, n) : writers ? 0 : -1; }
static bool q_ready(struct k_pipe const *q, int writers) { return q->wp > q->rp || !writers; }   // bytes, or the end

// a stateless dup (a console twin) still owes k_fd_free a way back to empty
static void k_row_zero(int fd) {
  struct k_source *s = k_source(fd);
  if (s) *s = (struct k_source) {0}; }

intptr_t pipe_readn(int fd, unsigned char *dst, uintptr_t n) {
  struct k_pipe *p = k_pipe_of(fd);
  return p ? q_read(p, p->wrefs, dst, n) : -1; }

intptr_t pipe_writen(int fd, unsigned char const *src, uintptr_t n) {
  struct k_pipe *p = k_pipe_of(fd);
  // no readers is gone; with no SIGPIPE the run drops as on EPIPE, and a `yes` into a dead pipe spins
  if (!p || !p->rrefs) return -1;
  return q_put(p, src, n); }

static bool pipe_rready(int fd) {
  struct k_pipe *p = k_pipe_of(fd);
  return p && q_ready(p, p->wrefs); }

static void pipe_free(struct k_pipe *p) {
  if (p->rrefs || p->wrefs) return;
  k_drop(p->buf);
  k_drop(p); }

static void pipe_rclose(int fd) {
  struct k_pipe *p = k_pipe_of(fd);
  k_row_zero(fd);
  if (p) p->rrefs--, pipe_free(p); }

static void pipe_wclose(int fd) {
  struct k_pipe *p = k_pipe_of(fd);
  k_row_zero(fd);
  if (p) p->wrefs--, pipe_free(p); }


static struct k_pty *k_pty_of(int fd) {
  struct k_source *s = k_source(fd);
  return s ? s->state : NULL; }

// the ptys /dev/ptmx made, by their number under /dev/pts
static struct k_pty *k_ptyn[64];

// is the slave side there for the master: open, or never opened yet
static bool pty_slive(struct k_pty const *t) { return t->srefs || !t->sopen; }

static void pty_free(struct k_pty *t) {
  if (t->mrefs || t->srefs || t->grefs) return;
  if (t->n >= 0) k_ptyn[t->n] = NULL;
  k_drop(t->in.buf), k_drop(t->out.buf), k_drop(t->ed.buf), k_drop(t->sig.buf);
  k_drop(t); }

// what the program writes, and what the discipline echoes: \n as \r\n under opost
static void pty_out(struct k_pty *t, unsigned char const *s, uintptr_t n) {
  uintptr_t i = 0;
  if (t->flags & pt_opost)
    for (uintptr_t j = 0; j < n; j++)
      if (s[j] == '\n') q_put(&t->out, s + i, j - i), q_put(&t->out, (unsigned char const*) "\r\n", 2), i = j + 1;
  q_put(&t->out, s + i, n - i); }

// a control key echoes as ^X, two columns
static void pty_echo(struct k_pty *t, unsigned char c) {
  if (!(t->flags & pt_echo)) return;
  unsigned char e[2] = {'^', c == 127 ? '?' : c + 64};
  if (c == 127 || (c < 32 && c != '\n' && c != '\t')) pty_out(t, e, 2);
  else pty_out(t, &c, 1); }

// the line's last character off, a whole utf-8 sequence, and off the glass too
static bool pty_rub(struct k_pty *t) {
  struct k_pipe *e = &t->ed;
  if (e->wp == e->rp) return false;
  do e->wp--; while (e->wp > e->rp && (e->buf[e->wp] & 0xc0) == 0x80);
  unsigned char c = e->buf[e->wp];
  for (int w = c < 32 && c != '\t' ? 2 : 1; w && t->flags & pt_echo; w--)
    pty_out(t, (unsigned char const*) "\b \b", 3);
  return true; }

static unsigned char pty_last(struct k_pty *t) {
  return t->ed.wp > t->ed.rp ? t->ed.buf[t->ed.wp - 1] : 0; }

static void pty_commit(struct k_pty *t) {
  q_put(&t->in, t->ed.buf + t->ed.rp, t->ed.wp - t->ed.rp);
  t->ed.rp = t->ed.wp = 0; }

static void pty_key(struct k_pty *t, unsigned char c) {
  if (c == '\r' && t->flags & pt_icrnl) c = '\n';
  if (t->flags & pt_isig && (c == 3 || c == 28 || c == 26)) {
    unsigned char sg = c == 3 ? 2 : c == 28 ? 3 : 20;
    t->ed.rp = t->ed.wp = 0, t->in.rp = t->in.wp = 0;   // what was typed goes with it
    pty_echo(t, c);
    if (t->fg && t->job.pg) k_proc_signal(-t->fg, sg);          // a process group's, sent here
    else if (t->fg) q_put(&t->sig, &sg, 1);
    return; }
  if (!(t->flags & pt_icanon)) { q_put(&t->in, &c, 1), pty_echo(t, c); return; }
  if (c == 127 || c == 8) { pty_rub(t); return; }
  if (c == 21) { while (pty_rub(t)) {} return; }               // ^U the line
  if (c == 23) {                                                // ^W the word
    while (pty_last(t) == ' ' && pty_rub(t)) {}
    while (pty_last(t) && pty_last(t) != ' ' && pty_rub(t)) {}
    return; }
  if (c == 4) { if (t->ed.wp == t->ed.rp) t->eofs++; else pty_commit(t); return; }
  q_put(&t->ed, &c, 1), pty_echo(t, c);
  if (c == '\n') pty_commit(t); }

static intptr_t pty_mreadn(int fd, unsigned char *dst, uintptr_t n) {
  struct k_pty *t = k_pty_of(fd);
  return t ? q_read(&t->out, pty_slive(t), dst, n) : -1; }

static intptr_t pty_mwriten(int fd, unsigned char const *src, uintptr_t n) {
  struct k_pty *t = k_pty_of(fd);
  if (!t || !pty_slive(t)) return -1;
  for (uintptr_t i = 0; i < n; i++) pty_key(t, src[i]);
  return (intptr_t) n; }

static bool pty_mready(int fd) {
  struct k_pty *t = k_pty_of(fd);
  return t && q_ready(&t->out, pty_slive(t)); }

static intptr_t pty_sreadn(int fd, unsigned char *dst, uintptr_t n) {
  struct k_pty *t = k_pty_of(fd);
  if (!t) return -1;
  uintptr_t a = t->in.wp - t->in.rp;
  if (a) {
    unsigned char const *b = t->in.buf + t->in.rp, *nl = t->flags & pt_icanon ? memchr(b, '\n', a) : NULL;
    if (nl) a = (uintptr_t) (nl - b) + 1;                      // one line at most
    return q_get(&t->in, dst, a < n ? a : n); }
  if (t->eofs) return t->eofs--, -1;
  return t->mrefs ? 0 : -1; }

static intptr_t pty_swriten(int fd, unsigned char const *src, uintptr_t n) {
  struct k_pty *t = k_pty_of(fd);
  if (!t || !t->mrefs) return -1;
  pty_out(t, src, n);
  return (intptr_t) n; }

static bool pty_sready(int fd) {
  struct k_pty *t = k_pty_of(fd);
  return t && (t->in.wp > t->in.rp || t->eofs || !t->mrefs); }

intptr_t pty_greadn(int fd, unsigned char *dst, uintptr_t n) {
  struct k_pty *t = k_pty_of(fd);
  return t ? q_read(&t->sig, t->mrefs, dst, n) : -1; }

static bool pty_gready(int fd) {
  struct k_pty *t = k_pty_of(fd);
  return t && q_ready(&t->sig, t->mrefs); }

// the terminal gone is a hangup: SIGHUP onto the signal row, before the row's end, and to the
// session's leader and a process group in front, which a SIGCONT wakes to hear it
static void pty_mclose(int fd) {
  struct k_pty *t = k_pty_of(fd);
  k_row_zero(fd);
  if (!t) return;
  bool last = !--t->mrefs;
  if (last && t->srefs && t->grefs) q_put(&t->sig, (unsigned char const*) "\1", 1);
  intptr_t g = last && t->job.pg ? t->fg : 0, s = last ? t->job.sid : 0;
  pty_free(t);
  if (s > 0) k_proc_signal(s, 1);
  if (g > 0) k_proc_signal(-g, 1), k_proc_signal(-g, 18); }
static void pty_sclose(int fd) {
  struct k_pty *t = k_pty_of(fd);
  k_row_zero(fd);
  if (t) t->srefs--, pty_free(t); }
static void pty_gclose(int fd) {
  struct k_pty *t = k_pty_of(fd);
  k_row_zero(fd);
  if (t) t->grefs--, pty_free(t); }

// the pty under a master or slave row, or NULL
struct k_pty *k_pty_row(intptr_t fd) {
  struct k_source const *s = fd < 0 ? NULL : k_source((int) fd);
  return s && (s->readn == pty_mreadn || s->readn == pty_sreadn) ? s->state : NULL; }

// a master's or a slave's row over t
static struct k_source pty_side(struct k_pty *t, bool slave) {
  return slave ? (struct k_source) { .readn = pty_sreadn, .writen = pty_swriten, .ready = pty_sready, .close = pty_sclose, .state = t }
               : (struct k_source) { .readn = pty_mreadn, .writen = pty_mwriten, .ready = pty_mready, .close = pty_mclose, .state = t }; }

static struct k_pty *pty_new(void) {
  struct k_pty *t = k_grab(sizeof *t);
  if (t) *t = (struct k_pty) { .rows = 24, .cols = 80, .n = -1,
                               .flags = pt_icanon | pt_echo | pt_isig | pt_icrnl | pt_opost };
  return t; }

// three fresh rows -- master, slave, signal -- cooked at 24x80
int k_fd_pty(int fds[3]) {
  struct k_pty *t = pty_new();
  if (!t) return -ENOMEM;
  t->mrefs = t->srefs = t->grefs = 1, t->sopen = true;
  struct k_source const rows[3] = { pty_side(t, false), pty_side(t, true),
    { .readn = pty_greadn, .ready = pty_gready, .close = pty_gclose, .state = t } };
  for (int i = 0; i < 3; i++) {
    int fd = k_fd_free();
    struct k_source *r = k_source_open(fd);
    if (!r) {
      for (int j = 0; j < i; j++) k_row_zero(fds[j]);
      k_drop(t);
      return -ENOMEM; }
    *r = rows[i], fds[i] = fd; }
  return 0; }

struct k_sigfd { uint64_t mask; int refs; };
static intptr_t sigfd_readn(int fd, unsigned char *d, uintptr_t n) { return (void) fd, (void) d, (void) n, 0; }
static void sigfd_close(int fd) {
  struct k_source const *s = k_source(fd);
  struct k_sigfd *f = s ? s->state : NULL;
  k_row_zero(fd);
  if (f && !--f->refs) k_drop(f); }

long k_fd_sigfd(uint64_t mask) {
  struct k_sigfd *f = k_grab(sizeof *f);
  if (!f) return -ENOMEM;
  *f = (struct k_sigfd) { mask, 1 };
  int fd = k_fd_free();
  struct k_source *r = k_source_open(fd);
  if (!r) return k_drop(f), -ENOMEM;
  *r = (struct k_source) { .readn = sigfd_readn, .close = sigfd_close, .state = f };
  return fd; }

static intptr_t bell_readn(int fd, unsigned char *d, uintptr_t n) { return (void) fd, (void) d, (void) n, 0; }
static bool bell_ready(int fd) { return (void) fd, k_bell_n != k_bell_heard; }
long k_fd_bell(void) {
  int fd = k_fd_free();
  struct k_source *r = k_source_open(fd);
  if (!r) return -ENOMEM;
  *r = (struct k_source) { .readn = bell_readn, .ready = bell_ready, .close = k_row_zero };
  return fd; }

// /dev/ptmx: a master alone, its slave /dev/pts/N locked until unlockpt -> the row, or -errno
long k_fd_ptmx(void) {
  int n = 0;
  while (n < (int) countof(k_ptyn) && k_ptyn[n]) n++;
  if (n == (int) countof(k_ptyn)) return -ENOSPC;
  struct k_pty *t = pty_new();
  if (!t) return -ENOMEM;
  int fd = k_fd_free();
  struct k_source *r = k_source_open(fd);
  if (!r) return k_drop(t), -ENOMEM;
  t->mrefs = 1, t->n = n, t->lock = true, k_ptyn[n] = t;
  *r = pty_side(t, false);
  return fd; }

// /dev/pts/N opened: a slave of a live, unlocked master -> the row, or -errno
long k_fd_pts(unsigned n) {
  struct k_pty *t = n < countof(k_ptyn) ? k_ptyn[n] : NULL;
  if (!t || !t->mrefs) return -ENOENT;
  if (t->lock) return -EIO;
  int fd = k_fd_free();
  struct k_source *r = k_source_open(fd);
  if (!r) return -ENOMEM;
  t->srefs++, t->sopen = true;
  *r = pty_side(t, true);
  return fd; }
bool k_pts_live(unsigned n) { return n < countof(k_ptyn) && k_ptyn[n] && k_ptyn[n]->mrefs; }

// a pty row's side, 1 master and 2 slave, 0 neither; *n its number under /dev/pts, -1 none
int k_pty_side(int fd, int *n) {
  struct k_source const *s = fd < 0 ? NULL : k_source(fd);
  int side = !s ? 0 : s->readn == pty_mreadn ? 1 : s->readn == pty_sreadn ? 2 : 0;
  if (side && n) *n = ((struct k_pty*) s->state)->n;
  return side; }

// TIOCSPTLCK on a master
int k_pty_lock(int fd, bool on) {
  if (k_pty_side(fd, NULL) != 1) return -ENOTTY;
  return k_pty_of(fd)->lock = on, 0; }

uint64_t *k_fd_sigmask(int fd) {
  struct k_source const *s = fd < 0 ? NULL : k_source(fd);
  return s && s->readn == sigfd_readn ? &((struct k_sigfd*) s->state)->mask : NULL; }

// a pipe end shares the queue and counts its sides; a ramfs fd shares the handle; a boot twin
// gets k_row_zero so its close frees the row
love_noinline int k_dup_row(int src, int at) {
  struct k_source *s = k_source(src);
  void *dir = s ? k_dir_twin(s) : NULL;         // a directory row: its own copy
  if (!s || !(s->readn || s->writen || s->putc || dir)) return -1;
  int fd = k_fd_free_at(at);
  if (s->readn == ram_readn && !s->state) return -1;
  struct k_source *t = k_source_open(fd);
  if (!t) return k_drop(dir), -1;
  s = k_source(src);                            // the grow may have moved the table
  *t = *s;
  if (dir) t->state = dir;
  // a dup shares the open file, its offset with it, as POSIX's does
  if (s->readn == ram_readn) ((struct k_fh*) s->state)->refs++;
  else if (s->readn == host_readn) ((struct k_hf*) s->state)->refs++;
  else if (s->readn == pipe_readn || s->writen == pipe_writen) {   // a fifo's row may be both
    struct k_pipe *q = s->state;
    q->rrefs += s->readn == pipe_readn, q->wrefs += s->writen == pipe_writen; }
  else if (s->readn == pty_mreadn) ((struct k_pty*) s->state)->mrefs++;
  else if (s->readn == pty_sreadn) ((struct k_pty*) s->state)->srefs++;
  else if (s->readn == pty_greadn) ((struct k_pty*) s->state)->grefs++;
  else if (s->readn == sigfd_readn) ((struct k_sigfd*) s->state)->refs++;
  else if (!t->close) t->close = k_row_zero;
  return fd; }
// sys.c's F_DUPFD (at the floor) and dup3; src == dst is dup3's refusal
long k_fd_dup(int src, int at) {
  if (at < 0 || at >= k_fd_most) return -EINVAL;
  int fd = k_dup_row(src, at);
  return fd < 0 ? -EBADF : fd; }
long k_fd_dup3(int src, int dst) {
  if (src == dst || dst < 0) return -EINVAL;
  if (dst >= k_fd_most) return -EBADF;           // past the table's ceiling, as dup2(2) says
  int nfd = k_dup_row(src, 0);
  if (nfd < 0) return -EBADF;
  struct k_source *d = k_source_open(dst);
  if (!d) { k_row_close(nfd); k_row_zero(nfd); return -ENOMEM; }
  if (d->close) d->close(dst);
  d = k_source(dst);                            // close zeroes through the live table
  struct k_source *n = k_source(nfd);
  *d = *n;
  *n = (struct k_source) {0};                   // the temp row retires; its state moved whole
  return dst; }

// pipe(2)'s rows, g-free, for sys.c's pipe2
long k_fd_pipe(int fds[2]) {
  struct k_pipe *p = k_grab(sizeof *p);
  if (!p) return -ENOMEM;
  *p = (struct k_pipe) { .rrefs = 1, .wrefs = 1 };
  int rfd = k_fd_free();
  struct k_source *rs = k_source_open(rfd);
  if (rs) *rs = (struct k_source) { .readn = pipe_readn, .ready = pipe_rready,
                                    .close = pipe_rclose, .state = p };
  int wfd = rs ? k_fd_free() : -1;
  struct k_source *ws = rs ? k_source_open(wfd) : NULL;
  if (!ws) {
    if (rs) k_row_zero(rfd);
    k_drop(p);
    return -ENOMEM; }
  *ws = (struct k_source) { .writen = pipe_writen, .close = pipe_wclose, .state = p };
  fds[0] = rfd, fds[1] = wfd;
  return 0; }


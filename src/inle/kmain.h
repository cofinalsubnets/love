// src/inle/kmain.h -- what kmain.c, kcons.c, kfd.c, kfs.c and kwords.c share: the fd rows,
// the console's grid, and the calls between them
#pragma once
#include "k.h"

// the source table: each fd's row of methods, a NULL one skipped (writes discard, reads
// the end, ready false); state is per row. grows through k_source_open to k_fd_most
struct k_source {
  // love.h's readn, one fd deeper: >0 bytes, 0 nothing, -1 end
  intptr_t (*readn)(int fd, unsigned char *dst, uintptr_t n),
  // >0 taken, 0 busy, -1 gone; asked before putc, so the ramfs can refuse a byte, not drop it
           (*writen)(int fd, unsigned char const *src, uintptr_t n);
  bool (*ready)(int fd);                // non-blocking probe
  void (*putc)(int fd, int c),
       (*flush)(int fd),
       (*close)(int fd),                // release per-fd state
       *state; };

// 100 Hz on every arch (mkvec.l's PIT divisor, a64's cntfrq/100): every deadline rounds up to it
#define k_tick_ms 10
static love_inline uintptr_t k_ticks_for(uintptr_t ms) { return (ms + k_tick_ms - 1) / k_tick_ms; }

#include "ffalloc.h"
extern struct mem *kmem;
extern uintptr_t kram_words;           // free RAM in words, summed by meminit
void k_seat_init(void);                // sys.c: environ and the std streams
void k_blk_init(void *dma);
void k_nvme_init(void *dma);           // x64/nvme.c, else kwords.c's weak none
void k_efi_disk_init(void);            // efi.c, a guest's disks
void k_cpu_fast(void);                 // x64/arch.c, the clock raised

struct k_fbs {
  volatile uint32_t *_;
  uint16_t width, height, pitch;
  uint8_t scale;
  uint32_t cap_px; };            // scale = px per glyph px; cap_px = the paper's bound
extern struct k_fbs kfb;

// kb_int decodes into q/qh/qt; g the modifiers; raw arms the scancode tap r/rh/rt. peer and
// snap ask for history scroll. a paste streams through q (pasting, pbr, pprev); a press anchors
// a selection (anchor, tp, clicks; at the cell). a window holding the paper (hold) takes the
// pointer on pq/pqh/pqt and hears the paper's size (sw, sh); grabbed, it hears a pointer of
// its own (vx, vy) that the real one's steps move, from its last place (lx, ly; lon once known)
struct k_kbs { uint8_t g, q[64], qh, qt; uint16_t lost;
                uint8_t raw, r[64], rh, rt;
                int16_t peer; uint8_t snap;          // shift+pgup/pgdn asks, a key snaps back
                uint8_t pasting, pbr, pprev, clicks;
                intptr_t anchor; uint64_t tp; uint32_t at;
                uint8_t hold, pqh, pqt; uint16_t pq[16][4], sw, sh;
                uint8_t grab, lon; uint16_t vx, vy, lx, ly; };
extern struct k_kbs kkb;

extern struct cb *kcb;
extern struct font const kface;
extern uint8_t *kqf;   // the loaded font (/proc/vt/font), vetted, or 0
uint32_t k_sn(uintptr_t rows, uintptr_t cols);
uint32_t k_hl(uintptr_t cols);
int kqpop(void);
uint16_t k_aimed(uint32_t v, int32_t d, uint32_t n);
intptr_t kb_readn(int fd, unsigned char *dst, uintptr_t n);
bool kb_ready(int fd);
void serial_putc1(int fd, int c), serial_flush(int fd);
void fbwash(void);
bool k_vt_rescale(unsigned v);
intptr_t k_ttyfd(struct g *g, word x);
struct g *k_tty(struct g *g);
void k_scan_arm(int on), k_hold_out(bool on), k_fb_touch(void);
int k_scan_pop(void);

extern struct k_source *k_sources;
extern int k_sources_n;
// the table's one bounds check
static love_inline struct k_source *k_source(int fd) {
 return fd >= 0 && fd < k_sources_n ? &k_sources[fd] : NULL; }

// a closed row is zeroed in place, never removed: any method at all is live
static love_inline bool k_row_live(int fd) {
 struct k_source const *s = k_source(fd);
 return s && (s->readn || s->writen || s->putc || s->flush || s->ready || s->close); }

// the run ring's head runs (love.c), its pid at node[2]; the main task reads 0
static love_inline intptr_t k_cur_pid(struct g *g) {
 union u *t = core_of(g)->tasks;
 return t && (t[2].x & 1) ? getcharm(t[2].x) : 0; }

// pipes: a k_source pair over one heap queue, each end counting holders. the read end answers
// 0 while a writer is open, -1 after; the queue grows, and a refused grow drops the byte
struct k_pipe { unsigned char *buf; uintptr_t cap, rp, wp; int rrefs, wrefs; };

// the pty: master, slave and signal rows over one k_pty. the master (a pier pane) writes keys
// through the line discipline into in and reads out; the slave the other way, \n as \r\n under
// opost. ^C ^\ ^Z put a signal on the signal row for the tethering task to answer with still.
// cooked, a read takes at most one whole line, ^D on an empty one the end; raw as the host's
enum { pt_icanon = 1, pt_echo = 2, pt_isig = 4, pt_icrnl = 8, pt_opost = 16 };
struct k_pty { struct k_pipe in, out, ed, sig; int mrefs, srefs, grefs, eofs;
               unsigned flags; uint16_t rows, cols; intptr_t fg; struct k_tjob job; };   // fg: a task's

struct k_source *k_source_open(int fd);
int k_fd_free(void);
intptr_t pipe_readn(int fd, unsigned char *dst, uintptr_t n);
intptr_t pipe_writen(int fd, unsigned char const *src, uintptr_t n);
intptr_t pty_greadn(int fd, unsigned char *dst, uintptr_t n);
struct k_pty *k_pty_row(intptr_t fd);
int k_fd_pty(int fds[3]);
int k_dup_row(int src, int at);

struct k_fh { int i, vt, refs; uintptr_t pos; bool w; };   // refs: the rows a dup shares it across
// shared by its dups, so the offset is too, as POSIX has it
struct k_hf { long h; uintptr_t pos; int refs; bool w; };

void k_dir_close(int fd);       // the directory row's close, and its brand
void *k_dir_twin(struct k_source const *s);
intptr_t ram_readn(int fd, unsigned char *dst, uintptr_t n);
intptr_t host_readn(int fd, unsigned char *dst, uintptr_t n);

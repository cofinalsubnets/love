// src/inle/kfs.c -- the filesystem: the ramfs over the initrd, /proc and /dev, the host mount,
// directories, and the posix calls on paths
#include "kmain.h"
#include "quay.h"
#include <errno.h>      // the E numbers only: no errno variable down here
// the ramfs: the initrd (srctree through lvfs.c) lays one row per file at boot, each section
// decoding at its first read; the first write copies a file into the heap. k_grab, not love_realloc:
// a vt method has no g. ms is the baked mtime
#include "archive/srctree.h"
#include "lvfs.h"
// the tree lives read-only under /love, so a module loads bytes the shell cannot have edited;
// the root holds src/inle/rootfs/, a second tar with no prefix
static char const k_home[] = "home";
static char const k_tree[] = "love";

// a strong k_baked bakes this link's own files: asked for the count, then to fill
__attribute__((weak)) int k_baked(struct vfs_file *rows, int cap) {
  return (void) rows, (void) cap, 0; }

// /proc/vt: the colours as xterm-256 indices, refreshed at open, applied at close; font
// takes a font.l font for the code points the built-in lacks, an empty write drops it; kbdin's
// bytes are typed at the console, as plan 9's are
static char const k_vtfg[] = "proc/vt/fg", k_vtbg[] = "proc/vt/bg",
                  k_vtscale[] = "proc/vt/scale", k_vtfont[] = "proc/vt/font", k_vtkbd[] = "proc/vt/kbdin";
// /proc/lift: a path written asks the seat to carry that file out (the page's download)
static char const k_plift[] = "proc/lift";
__attribute__((weak)) void k_lift_ask(unsigned char const *p, uintptr_t n) { (void) p; (void) n; }
// filled at open from the running machine, below the grow door they need
static char const k_pmem[] = "proc/meminfo";
static char const k_pcmd[] = "proc/cmdline";
static char const k_pself[] = "proc/self/exe";        // love itself, as a process execs it
// the board's firmware facts, `key value` rows; empty where the machine has none to ask
static char const k_pboard[] = "proc/board";
__attribute__((weak)) int k_board(char *b) { (void) b; return 0; }
// the image a love process wakes from: the door's, else the kernel's own baked one, else the
// one bake renamed in while none stands. no other door writes, moves or removes it
static char const k_pimg[] = "proc/image";
static bool k_img(char const *p, uintptr_t n) { return n == sizeof k_pimg - 1 && !memcmp(p, k_pimg, n); }
// the file the door carried in beside the kernel
static char const k_pinitrd[] = "proc/initrd";
// null is the table's empty slot, zero that slot with a read door: entries only for stat and dents
static char const k_dnull[] = "dev/null", k_dzero[] = "dev/zero", k_durandom[] = "dev/urandom",
                  k_decm[] = "dev/ecm", k_dhci[] = "dev/hci", k_dptmx[] = "dev/ptmx", k_dpts[] = "dev/pts";
// dev/pts/N -> N, else -1
static int k_pts_num(char const *p, uintptr_t n) {
  uintptr_t const pre = sizeof k_dpts;            // "dev/pts/"
  if (n <= pre || n > pre + 2 || memcmp(p, k_dpts, pre - 1) || p[pre - 1] != '/') return -1;
  int v = 0;
  for (uintptr_t i = pre; i < n; i++) {
    if (p[i] < '0' || p[i] > '9' || (i == pre && p[i] == '0' && n > pre + 1)) return -1;
    v = v * 10 + (p[i] - '0'); }
  return v; }
// ..and back: dev/pts/N into b, its length
static uintptr_t k_pts_path(char *b, int v) {
  memcpy(b, k_dpts, sizeof k_dpts - 1);
  uintptr_t k = sizeof k_dpts - 1;
  b[k++] = '/';
  if (v >= 10) b[k++] = (char) ('0' + v / 10);
  b[k++] = (char) ('0' + v % 10);
  return k; }
// 0 neither, 1 null, 2 zero, 3 urandom, 4 ecm, 5 hci
static int k_dev_slot(char const *p, uintptr_t n) {
  if (n == sizeof k_dnull - 1 && !memcmp(p, k_dnull, n)) return 1;
  if (n == sizeof k_dzero - 1 && !memcmp(p, k_dzero, n)) return 2;
  if (n == sizeof k_durandom - 1 && !memcmp(p, k_durandom, n)) return 3;
  if (n == sizeof k_decm - 1 && !memcmp(p, k_decm, n)) return 4;
  if (n == sizeof k_dhci - 1 && !memcmp(p, k_dhci, n)) return 5;
  return 0; }
static intptr_t k_zero_readn(int fd, unsigned char *dst, uintptr_t n) {
  return memset(dst, 0, n), (intptr_t) n; }
// the machine's random bytes, n or fewer; a machine with no source answers 0, the end at once
__attribute__((weak)) uintptr_t k_entropy(unsigned char *p, uintptr_t n) { (void) p; (void) n; return 0; }
static intptr_t k_rand_readn(int fd, unsigned char *dst, uintptr_t n) {
  uintptr_t k = k_entropy(dst, n);
  return k ? (intptr_t) k : -1; }
// a row with no hook is no row (k_dup_row refuses it), and 2>/dev/null dups this one
static intptr_t k_null_writen(int fd, unsigned char const *src, uintptr_t n) {
  return (intptr_t) n; }
static bool k_dev_ready(int fd) { return true; }
// a usb ethernet link's frames, each two bytes of length (high first) then the frame, both
// ways; a machine with no link answers the end at once
__attribute__((weak)) int k_ecm_ready(void) { return 1; }
__attribute__((weak)) intptr_t k_ecm_read(unsigned char *dst, uintptr_t n) { (void) dst; (void) n; return -1; }
__attribute__((weak)) intptr_t k_ecm_write(unsigned char const *src, uintptr_t n) { (void) src; (void) n; return -1; }
static intptr_t k_ecm_readn(int fd, unsigned char *dst, uintptr_t n) { return k_ecm_read(dst, n); }
static intptr_t k_ecm_writen(int fd, unsigned char const *src, uintptr_t n) { return k_ecm_write(src, n); }
static bool k_ecm_ok(int fd) { return k_ecm_ready() != 0; }
// a bluetooth controller's hci, its h4 bytes both ways; a machine with no radio answers the end
__attribute__((weak)) int k_hci_ready(void) { return 1; }
__attribute__((weak)) intptr_t k_hci_read(unsigned char *dst, uintptr_t n) { (void) dst; (void) n; return -1; }
__attribute__((weak)) intptr_t k_hci_write(unsigned char const *src, uintptr_t n) { (void) src; (void) n; return -1; }
static intptr_t k_hci_readn(int fd, unsigned char *dst, uintptr_t n) { return k_hci_read(dst, n); }
static intptr_t k_hci_writen(int fd, unsigned char const *src, uintptr_t n) { return k_hci_write(src, n); }
static bool k_hci_ok(int fd) { return k_hci_ready() != 0; }

// 0 neither, 1 fg, 2 bg, 3 the glyph scale, 4 the lift, 5 the font, 6 the typed keys
static int k_vt_slot(char const *p, uintptr_t n) {
  if (n == sizeof k_vtfg - 1 && !memcmp(p, k_vtfg, n)) return 1;
  if (n == sizeof k_vtbg - 1 && !memcmp(p, k_vtbg, n)) return 2;
  if (n == sizeof k_vtscale - 1 && !memcmp(p, k_vtscale, n)) return 3;
  if (n == sizeof k_plift - 1 && !memcmp(p, k_plift, n)) return 4;
  if (n == sizeof k_vtfont - 1 && !memcmp(p, k_vtfont, n)) return 5;
  if (n == sizeof k_vtkbd - 1 && !memcmp(p, k_vtkbd, n)) return 6;
  return 0; }


// /mnt/host: a seat with files of its own (the page's storage, a node directory) answers
// k_host, one call an operation, the path relative to the mount; metal's kh_here is 0, no mount
enum { kh_here, kh_stat, kh_open, kh_pread, kh_pwrite, kh_trunc, kh_close, kh_fstat,
       kh_list, kh_mkdir, kh_rmdir, kh_unlink, kh_rename };
__attribute__((weak)) long k_host(long op, long a, long b, long c, long d, long e) {
  (void) a, (void) b, (void) c, (void) d, (void) e;
  return op == kh_here ? 0 : -ENODEV; }
static char const k_mnt[] = "mnt/host";
#define k_mnt_n (sizeof k_mnt - 1)
static bool k_mnt_up;                          // k_fs_init laid the mount
// where a path's tail under the mount starts, k_mnt_n for the mount itself, -1 elsewhere
static intptr_t k_hosted(char const *cp, uintptr_t cn) {
  if (!k_mnt_up || cn < k_mnt_n || memcmp(cp, k_mnt, k_mnt_n)) return -1;
  if (cn == k_mnt_n) return (intptr_t) cn;
  return cp[k_mnt_n] == '/' ? (intptr_t) k_mnt_n + 1 : -1; }

// a move or a removal leaves these be: a special row, and every directory above one
static char const *const k_pins[] = { k_vtfg, k_vtbg, k_vtscale, k_vtfont, k_vtkbd, k_plift,
                                      k_pmem, k_pcmd, k_pself, k_pboard, k_dnull, k_dzero, k_durandom, k_decm, k_dptmx, k_dpts, k_mnt };
// one entry per baked row, growing with create and mkdir. the cwd is canonical ("" the root)
static struct vfs k_fs = { .cwd = "home", .cwd_n = 4, .ro = k_tree, .pins = k_pins,
                           .npins = countof(k_pins), .grab = k_grab, .drop = k_drop, .now = k_clock_ms };

// the devices stat names: the ramfs, the host's mount, pipes, the console
enum { k_dev_ram = 1, k_dev_host, k_dev_pipe, k_dev_con };
// an inode: a ramfs entry's row + 1, as a listing numbers it; what has no row (the root, a bare
// prefix, a hosted path) a hash of its path, its top bit keeping it off the rows
static uintptr_t k_path_ino(char const *p, uintptr_t n) {
  uint32_t h = 2166136261u;
  for (uintptr_t k = 0; k < n; k++) h = (h ^ (unsigned char) p[k]) * 16777619u;
  return (h & 0x3fffffff) | 0x40000000; }
static uintptr_t k_ino(char const *cp, uintptr_t cn) {
  int i = cn ? vfs_find(&k_fs, cp, cn) : -1;
  return i >= 0 ? (uintptr_t) i + 1 : k_path_ino(cp, cn); }
// a child's inode, dir/name joined as a canonical path is
static uintptr_t k_kid_ino(char const *p, uintptr_t pn, char const *e, uintptr_t k, bool host) {
  char b[256];
  if (pn + 1 + k > sizeof b) return k_path_ino(e, k);
  memcpy(b, p, pn), b[pn] = '/';
  uintptr_t at = pn ? pn + 1 : 0;
  memcpy(b + at, e, k);
  return host ? k_path_ino(b, at + k) : k_ino(b, at + k); }

// laid on first use, idempotent; a refusal leaves the console standing (ENOMEM)
static bool k_fs_init(void) {
  if (k_fs.ents) return true;
  if (!k_fs.bakes && !vfs_untar(&k_fs, k_tree, srctree, srctree_len, rootfs, rootfs_len)) return false;
  // the door's image, else the kernel's own baked one, so a love process wakes rather than bakes.
  // an unbaked binary's stub is two words, no image
  void const *im = kboot.image;
  uintptr_t imn = kboot.image_len;
  if (k_no_image) imn = 0;
  else if (!imn && !(baked_pick(&im, &imn) && imn > 2 * sizeof(uint64_t))) imn = 0;
  int bn = k_fs.extra ? 0 : k_baked(NULL, 0),
      xn = bn + (!k_fs.extra && imn) + (!k_fs.extra && kboot.initrd_len);
  if (xn > 0) {
    struct vfs_file *xr = k_grab((uintptr_t) xn * sizeof *xr);
    if (!xr) return false;
    int m = bn ? k_baked(xr, bn) : 0;
    if (imn) xr[m++] = (struct vfs_file) { k_pimg, im, imn, 0 };
    if (kboot.initrd_len) xr[m++] = (struct vfs_file) { k_pinitrd, kboot.initrd, kboot.initrd_len, 0 };
    k_fs.extra = xr, k_fs.extra_n = m; }
  // laid empty and owned; one with `to` is a link, its target heap since k_ent_gc frees it
  static struct { char const *path, *to; uintptr_t mode; bool dir; } const rows[] = {
    { "tmp", NULL, 0755, true },
    { "var/tmp", NULL, 0755, true },
    { k_vtfg, NULL, 0644, false }, { k_vtbg, NULL, 0644, false },     // the console's colours
    { k_pmem, NULL, 0444, false },                                    // filled at each open
    { k_dnull, NULL, 0666, false }, { k_dzero, NULL, 0666, false },   // always empty (k_dev_slot)
    { k_durandom, NULL, 0444, false },
    { k_decm, NULL, 0666, false }, { k_dhci, NULL, 0666, false },
    { k_dptmx, NULL, 0020666, false }, { k_dpts, NULL, 0755, true },   // ptys (kfd.c's k_fd_ptmx)
    { k_pboard, NULL, 0444, false },                                   // filled at each open
    { "usr/bin", NULL, 0755, true },
    { k_vtscale, NULL, 0644, false },                                  // the glyph scale
    { k_pcmd, NULL, 0444, false },                                     // the boot line, at each open
    { k_pself, NULL, 0755, false },                                    // empty: sys.c execs it by name
    { k_plift, NULL, 0644, false },                                    // written, never read
    { "bin", "/usr/bin", 0777, false }, { "sbin", "/usr/bin", 0777, false },
    { "usr/sbin", "/usr/bin", 0777, false },
    { k_home, NULL, 0755, true },                                      // where the shell starts
    { k_vtfont, NULL, 0644, false },                                   // written, never read
    { k_vtkbd, NULL, 0644, false },                                    // written, never read
    { "proc/src", "/love", 0777, false },                              // the tree's old name
    { k_mnt, NULL, 0755, true } };                                     // the seat's own files: last
  int n = vfs_lay(&k_fs, (int) countof(rows));
  if (n < 0) return false;
  struct vfs_ent *t = k_fs.ents;
  // the mount only where the seat has files; else its slot stays zero, the next create's
  k_mnt_up = k_host(kh_here, 0, 0, 0, 0, 0) > 0;
  for (uintptr_t k = 0; k < countof(rows) - !k_mnt_up; k++) {
    char *to = rows[k].to ? vfs_strdup(&k_fs, rows[k].to, strlen(rows[k].to)) : NULL;
    t[n + k] = (struct vfs_ent) { .path = rows[k].path, .bake = -1, .ms = k_clock_ms(), .ams = k_clock_ms(),
                                .mode = rows[k].mode, .own = true, .live = true,
                                .dir = rows[k].dir || (rows[k].to && !to), .to = to }; }
  return true; }

// one open file, on the row's state, which the close frees


// the handle behind an fd, NULL for a non-ramfs row: the readn method says what state is
static love_inline struct k_fh *k_fh(int fd) {
  struct k_source *s = k_source(fd);
  return s && s->readn == ram_readn ? s->state : NULL; }

bool k_fs_rdonly(int fd) {
  struct k_fh *h = k_fh(fd);
  return h && !h->w; }

// the bytes behind fd where they never move or change, a row the kernel carries whole (no
// heap copy, no tree member) -> them, *n their length; NULL for any other
unsigned char const *k_fd_fixed(int fd, uintptr_t *n) {
  struct k_fh *h = k_fh(fd);
  struct vfs_ent const *e = h ? &k_fs.ents[h->i] : NULL;
  if (!e || e->own || e->bake < 0 || (e->bake < k_fs.bakes_n && k_fs.bakes[e->bake].tree)) return NULL;
  return vfs_blob(&k_fs, h->i, n); }


// sys.c's seek, -errno on failure; whence is SEEK_*
static struct k_hf *k_hf(int fd);
static long k_host_lseek(struct k_hf *f, long off, int whence);
long k_fd_lseek(int fd, long off, int whence) {
  if (!k_row_live(fd)) return -9;                        // EBADF
  if (k_hf(fd)) return k_host_lseek(k_hf(fd), off, whence);
  struct k_fh *h = k_fh(fd);
  if (!h) return -29;                                    // ESPIPE: a console or a pipe
  if (whence < 0 || whence > 2) return -22;              // EINVAL
  uintptr_t len = vfs_size(&k_fs, h->i);
  intptr_t at = off + (whence == 1 ? (intptr_t) h->pos
                     : whence == 2 ? (intptr_t) len : 0);
  if (at < 0) return -22;
  return (long) (h->pos = (uintptr_t) at); }

// truncate: cut, or stretched with zeros; a reader's row is refused, as linux does
long k_fd_truncate(int fd, long n) {
  if (!k_row_live(fd)) return -9;                        // EBADF
  struct k_hf *hf = k_hf(fd);
  if (hf) return !hf->w ? -9 : n < 0 ? -22 : k_host(kh_trunc, hf->h, n, 0, 0, 0);
  struct k_fh *h = k_fh(fd);
  if (!h) return -22;                                    // EINVAL: a console or a pipe
  if (!h->w) return -9;
  if (n < 0) return -22;
  if (!vfs_fit(&k_fs, h->i, (uintptr_t) n)) return -12;           // ENOMEM
  struct vfs_ent *e = &k_fs.ents[h->i];
  if ((uintptr_t) n > e->len) memset(e->bytes + e->len, 0, (uintptr_t) n - e->len);
  e->len = (uintptr_t) n, e->ms = k_clock_ms();
  return 0; }

// at the open of a read; memory refusing leaves the last content, a stale number answerable
static void k_vt_read(int i, int slot) {
  // serial-only: empty rather than the last write
  if (!kcb || slot >= 4) { k_fs.ents[i].len = 0; return; }   // the lift, font and keys are written, never read
  // the colours come off the pen, the scale off the paper
  unsigned v = slot == 3 ? kfb.scale : cb_val(slot == 1 ? kcb->def_fg : kcb->def_bg) & 255u;
  char d[4]; int n = 0;
  if (v >= 100) d[n++] = (char) ('0' + v / 100);
  if (v >= 10)  d[n++] = (char) ('0' + v / 10 % 10);
  d[n++] = (char) ('0' + v % 10);
  d[n++] = '\n';
  if (!vfs_fit(&k_fs, i, (uintptr_t) n)) return;
  memcpy(k_fs.ents[i].bytes, d, (uintptr_t) n);
  k_fs.ents[i].len = (uintptr_t) n; }

// vetted, then copied out of the entry, whose bytes move on the next write; a failure keeps the old
static void k_vt_font(unsigned char const *b, uintptr_t n) {
  uint8_t *q = 0;
  if (n) {
    if (!cb_font_ok(b, n) || !(q = k_grab(n))) return;
    memcpy(q, b, n); }
  if (kqf) k_drop(kqf);
  kqf = q;
  if (kcb) fbwash(); }

// at the close of a write: a leading number is the grammar, past 256 or none leaves the console
static void k_vt_write(int i, int slot) {
  unsigned char const *b = k_fs.ents[i].bytes;
  uintptr_t len = k_fs.ents[i].len, j = 0;
  // the lift takes the bytes as a path, less a trailing newline, and needs no console
  if (slot == 4) {
    while (len && (b[len - 1] == '\n' || b[len - 1] == '\r')) len--;
    if (len) k_lift_ask(b, len);
    return; }
  if (slot == 5) return k_vt_font(b, len);
  if (slot == 6) { for (uintptr_t k = 0; k < len; k++) kq(b[k]);   // typed once: the next write starts empty
                   k_fs.ents[i].len = 0; return; }
  if (!kcb) return;
  unsigned v = 0;
  while (j < len && b[j] >= '0' && b[j] <= '9' && v < 256) v = v * 10 + (unsigned) (b[j++] - '0');
  if (!j || v > 255) return;
  if (slot == 3) { k_vt_rescale(v); return; }   // a scale is a new grid, not a new pen
  cb_recolor(kcb, slot == 1 ? cb_ink(cb_idx, v) : kcb->def_fg,
                  slot == 1 ? kcb->def_bg : cb_ink(cb_idx, v)); }

// /proc's live rows, filled at open from the free list and the collector: `key value` lines, in words
static int k_proc_slot(char const *p, uintptr_t n) {
  if (n == sizeof k_pmem - 1 && !memcmp(p, k_pmem, n)) return 1;
  if (n == sizeof k_pcmd - 1 && !memcmp(p, k_pcmd, n)) return 2;
  if (n == sizeof k_pboard - 1 && !memcmp(p, k_pboard, n)) return 3;
  return 0; }

static int k_dec(char *b, int at, uintptr_t v) {
  char d[24]; int n = 0;
  do d[n++] = (char) ('0' + v % 10); while (v /= 10);
  while (n) b[at++] = d[--n];
  return at; }
static int k_row(char *b, int at, char const *k, uintptr_t v) {
  while (*k) b[at++] = *k++;
  b[at++] = ' ';
  at = k_dec(b, at, v);
  b[at++] = '\n';
  return at; }
// linux's shape, `Key:` and kB, for the readers written against it (free, top, cook -j)
static int k_kb(char *b, int at, char const *k, uintptr_t words) {
  while (*k) b[at++] = *k++;
  b[at++] = ':', b[at++] = ' ';
  at = k_dec(b, at, words * sizeof(uintptr_t) / 1024);
  for (char const *u = " kB\n"; *u; u++) b[at++] = *u;
  return at; }

static int k_meminfo(char *b) {
  uintptr_t free = 0, blocks = 0, big = 0, up = 1;
  for (struct mem const *m = kmem; m; m = m->next)
    free += m->len, blocks++, big = m->len > big ? m->len : big,
    up &= !m->next || after((struct mem*) m) < m->next;      // ascending, no two touching
  int at = k_row(b, 0, "ram-words", kram_words);
  at = k_row(b, at, "free-words", free);
  at = k_row(b, at, "free-blocks", blocks);
  at = k_row(b, at, "free-largest", big);
  at = k_row(b, at, "free-ordered", up);
  // heap bytes only: a baked row costs the image, not the RAM
  uintptr_t ents = 0, bytes = 0;
  for (int i = 0; i < k_fs.n; i++)
    if (k_fs.ents[i].live) ents++, bytes += k_fs.ents[i].own ? k_fs.ents[i].cap : 0;
  at = k_row(b, at, "fs-entries", ents);
  at = k_row(b, at, "fs-heap-bytes", bytes);
  // no page cache: what is free is all there is to have
  at = k_kb(b, at, "MemTotal", kram_words);
  at = k_kb(b, at, "MemFree", free);
  return k_kb(b, at, "MemAvailable", free); }

// the program word, then the raw boot line, as linux writes its own
static int k_bootline(char *b) {
  int at = 0;
  for (char const *k = "love"; *k; k++) b[at++] = *k;
  if (kboot.cmdline[0]) {
    b[at++] = ' ';
    for (char const *s = kboot.cmdline; *s; s++) b[at++] = *s; }
  b[at++] = '\n';
  return at; }

// at the open of a read; a refusal leaves the last content
static void k_proc_read(int i, int slot) {
  char b[768 + sizeof kboot.cmdline];              // /proc/cmdline is the line and "love "
  int n = slot == 1 ? k_meminfo(b) : slot == 2 ? k_bootline(b) : k_board(b);
  if (!vfs_fit(&k_fs, i, (uintptr_t) n)) return;
  memcpy(k_fs.ents[i].bytes, b, (uintptr_t) n);
  k_fs.ents[i].len = (uintptr_t) n; }

intptr_t ram_readn(int fd, unsigned char *dst, uintptr_t n) {
  struct k_fh *h = k_fh(fd);
  if (!h) return -1;
  uintptr_t len;
  unsigned char const *p = vfs_blob(&k_fs, h->i, &len);
  // the end, never 0: a file does not grow under its reader, so 0 would park the scheduler
  if (h->pos >= len) return -1;
  uintptr_t k = len - h->pos;
  if (k > n) k = n;
  memcpy(dst, p + h->pos, k);
  h->pos += k;
  struct vfs_ent *e = &k_fs.ents[h->i];
  if (e->ams <= e->ms) e->ams = k_clock_ms();   // relatime: a read past the last write marks it
  return (intptr_t) k; }

static intptr_t ram_writen(int fd, unsigned char const *src, uintptr_t n) {
  struct k_fh *h = k_fh(fd);
  if (!h || !h->w) return -1;                  // read-only: gone, not silently taken
  if (!n) return 0;
  if (n > (uintptr_t) INTPTR_MAX - h->pos) return -1;
  if (!vfs_fit(&k_fs, h->i, h->pos + n)) return -1;
  struct vfs_ent *e = &k_fs.ents[h->i];
  // a gap (a truncate under an append fd) reads as zeros, never the last tenant's bytes
  if (h->pos > e->len)
    memset(e->bytes + e->len, 0, h->pos - e->len);
  memcpy(e->bytes + h->pos, src, n);
  h->pos += n;
  if (h->pos > e->len) e->len = h->pos;
  e->ms = k_clock_ms();
  return (intptr_t) n; }

static bool ram_ready(int fd) { return true; }

static void ram_close(int fd) {
  struct k_source *s = k_source(fd);
  if (!s) return;
  struct k_fh *h = s->state;
  *s = (struct k_source) {0};                 // the row is free again
  if (h && --h->refs > 0) return;             // the handle stays with its other rows
  if (h && h->vt && h->w) k_vt_write(h->i, h->vt);   // the write lands when the writer is done
  if (h && k_fs.ents[h->i].refs) k_fs.ents[h->i].refs--, vfs_gc(&k_fs, h->i);
  k_drop(h); }

// a fifo: one pipe while any end is open, which holds its entry; rgen and wgen count each
// side's opens, so an opener waiting on the other side sees one that came and went
struct k_fifo { struct k_pipe q; int i; uint32_t rgen, wgen; struct k_fifo *next; };
static struct k_fifo *k_fifos;

static bool k_ent_fifo(int i) { return (k_fs.ents[i].mode & 0170000) == 0010000; }

static bool fifo_ready(int fd) {
  struct k_fifo const *f = k_source(fd)->state;
  return f->q.wp > f->q.rp || !f->q.wrefs; }

static void fifo_close(int fd) {
  struct k_source *s = k_source(fd);
  if (!s) return;
  struct k_fifo *f = s->state;
  bool r = s->readn == pipe_readn, w = s->writen == pipe_writen;
  *s = (struct k_source) {0};
  if (!f) return;
  f->q.rrefs -= r, f->q.wrefs -= w;
  if (f->q.rrefs || f->q.wrefs) return;
  for (struct k_fifo **l = &k_fifos; *l; l = &(*l)->next)
    if (*l == f) { *l = f->next; break; }
  k_fs.ents[f->i].refs--, vfs_gc(&k_fs, f->i);   // an unlinked fifo goes with its last end
  k_drop(f->q.buf), k_drop(f); }

// entry i's end: side 1 reads, 2 writes, 3 both -> an fd | -ENOMEM
static int k_fifo_open(int i, int side) {
  struct k_fifo *f = k_fifos;
  while (f && f->i != i) f = f->next;
  bool fresh = !f;
  if (fresh && !(f = k_grab(sizeof *f))) return -ENOMEM;
  int fd = k_fd_free();
  struct k_source *s = k_source_open(fd);
  if (!s) return fresh ? k_drop(f), -ENOMEM : -ENOMEM;
  if (fresh) *f = (struct k_fifo) { .i = i, .next = k_fifos }, k_fifos = f, k_fs.ents[i].refs++;
  *s = (struct k_source) { .readn = side & 1 ? pipe_readn : NULL, .writen = side & 2 ? pipe_writen : NULL,
                           .ready = side & 1 ? fifo_ready : NULL, .close = fifo_close, .state = f };
  f->q.rrefs += side & 1, f->q.wrefs += side >> 1;
  f->rgen += side & 1, f->wgen += side >> 1;
  k_bell();                                      // an opener waiting on this side may go on
  return fd; }

// a fifo row -> its sides (1 reads, 2 writes), *gen the other side's opens so far; 0 any other row
int k_fd_fifo(int fd, uint32_t *gen) {
  struct k_source *s = k_source(fd);
  if (!s || s->close != fifo_close) return 0;
  struct k_fifo const *f = s->state;
  int side = (s->readn ? 1 : 0) | (s->writen ? 2 : 0);
  *gen = side == 1 ? f->wgen : f->rgen;
  return side; }

// has a one-sided fifo row's other side opened since gen, or is it open now?
bool k_fd_fifo_met(int fd, uint32_t gen) {
  uint32_t now;
  int side = k_fd_fifo(fd, &now);
  struct k_fifo const *f = side ? k_source(fd)->state : NULL;
  return !f || side == 3 || now != gen || (side == 1 ? f->q.wrefs : f->q.rrefs) > 0; }

intptr_t host_readn(int fd, unsigned char *dst, uintptr_t n) {
  struct k_hf *f = k_source(fd)->state;
  long k = k_host(kh_pread, f->h, (long) dst, (long) n, (long) f->pos, 0);
  if (k <= 0) return -1;                       // the end, never 0: that would park the reader
  f->pos += (uintptr_t) k;
  return k; }
static intptr_t host_writen(int fd, unsigned char const *src, uintptr_t n) {
  struct k_hf *f = k_source(fd)->state;
  if (!f->w) return -1;
  if (!n) return 0;
  long k = k_host(kh_pwrite, f->h, (long) src, (long) n, (long) f->pos, 0);
  if (k <= 0) return -1;
  f->pos += (uintptr_t) k;
  return k; }
static void host_close(int fd) {
  struct k_source *s = k_source(fd);
  if (!s) return;
  struct k_hf *f = s->state;
  if (f && --f->refs <= 0) k_host(kh_close, f->h, 0, 0, 0, 0), k_drop(f);
  *s = (struct k_source) {0}; }
static struct k_hf *k_hf(int fd) {
  struct k_source *s = k_source(fd);
  return s && s->readn == host_readn ? s->state : NULL; }
static long k_host_lseek(struct k_hf *f, long off, int whence) {
  if (whence < 0 || whence > 2) return -EINVAL;
  long st[3] = { 0, 0, 0 };
  if (whence == 2) {
    long e = k_host(kh_fstat, f->h, (long) st, 0, 0, 0);
    if (e) return e; }
  long at = off + (whence == 1 ? (long) f->pos : whence == 2 ? st[0] : 0);
  if (at < 0) return -EINVAL;
  return (long) (f->pos = (uintptr_t) at); }
// the seat's stat -> size, ms, mode with the kind over the bits
static int k_host_stat(char const *p, uintptr_t n, uintptr_t *st3) {
  long r[3] = { 0, 0, 0 };
  long e = k_host(kh_stat, (long) p, (long) n, (long) r, 0, 0);
  if (e) return (int) e;
  st3[0] = (uintptr_t) r[0], st3[1] = (uintptr_t) r[1], st3[2] = (uintptr_t) r[2];
  return 0; }
static int k_host_open(char const *p, uintptr_t n, char m) {
  if (!n) return -EISDIR;                      // the mount is a directory
  long h = k_host(kh_open, (long) p, (long) n, m, 0, 0);
  if (h < 0) return (int) h;
  int fd = k_fd_free();
  struct k_hf *f = k_grab(sizeof *f);
  struct k_source *s = f ? k_source_open(fd) : NULL;
  if (!s) { k_drop(f); k_host(kh_close, h, 0, 0, 0, 0); return -ENOMEM; }
  long st[3] = { 0, 0, 0 };
  if (m == 'a') k_host(kh_fstat, h, (long) st, 0, 0, 0);
  *f = (struct k_hf) { .h = h, .pos = (uintptr_t) st[0], .ino = k_path_ino(p, n), .refs = 1, .w = m != 'r' };
  *s = (struct k_source) { .readn = host_readn, .writen = host_writen,
                           .ready = ram_ready, .close = host_close, .state = f };
  return fd; }

// -> an fd | -errno. m: r read, w truncate, a append, c and o in place from the start; w a c
// create under a directory parent. a directory does not open: readdir is its read door
love_noinline int k_fs_open(char const *p, uintptr_t pn, char m) {
  bool rw = m >= 'A' && m <= 'Z';               // a capital reads as well, which only a fifo heeds
  if (rw) m = (char) (m + 32);
  if (m != 'r' && m != 'w' && m != 'a' && m != 'c' && m != 'o') return -EINVAL;
  if (!k_fs_init()) return -ENOMEM;
  char cp[256];
  intptr_t cn = vfs_walk(&k_fs, p, pn, cp, true);
  if (cn < 0) return (int) cn;
  intptr_t ho = k_hosted(cp, (uintptr_t) cn);
  if (ho >= 0) return k_host_open(cp + ho, (uintptr_t) (cn - ho), m);
  if (vfs_ro(&k_fs, cp, (uintptr_t) cn)) {                // the tree is read only, the mount a directory
    if (m != 'r') return -EROFS;
    if (cn == (intptr_t) sizeof k_tree - 1) return -EISDIR; }
  // the ramfs reads no mode bits: 0444 is a label, and this the refusal
  if ((k_proc_slot(cp, (uintptr_t) cn) || k_img(cp, (uintptr_t) cn)) && m != 'r') return -EROFS;
  if (!cn) return -EISDIR;                       // the root is a directory
  if (cn == (intptr_t) sizeof k_dptmx - 1 && !memcmp(cp, k_dptmx, (uintptr_t) cn)) return (int) k_fd_ptmx();
  { int pn_ = k_pts_num(cp, (uintptr_t) cn);
    if (pn_ >= 0) return (int) k_fd_pts((unsigned) pn_); }
  { int dv = k_dev_slot(cp, (uintptr_t) cn);     // no handle, no bytes, no entry
    if (dv) {
      int dfd = k_fd_free();
      struct k_source *ds = k_source_open(dfd);
      if (!ds) return -ENOMEM;
      // null has no readn (k_row_read answers the end) but says ready, or its reader parks for good
      *ds = dv == 2 ? (struct k_source) { .readn = k_zero_readn, .ready = k_dev_ready }
          : dv == 3 ? (struct k_source) { .readn = k_rand_readn, .ready = k_dev_ready }
          : dv == 4 ? (struct k_source) { .readn = k_ecm_readn, .writen = k_ecm_writen, .ready = k_ecm_ok }
          : dv == 5 ? (struct k_source) { .readn = k_hci_readn, .writen = k_hci_writen, .ready = k_hci_ok }
                    : (struct k_source) { .writen = k_null_writen, .ready = k_dev_ready };
      return dfd; } }
  int i = vfs_find(&k_fs, cp, (uintptr_t) cn);
  if (i >= 0 && k_fs.ents[i].dir) return -EISDIR;
  if (i >= 0 && k_ent_fifo(i)) return k_fifo_open(i, m == 'r' ? 1 : rw ? 3 : 2);   // no truncate
  bool made = false;
  if (i < 0) {
    // an 'r' miss stays one vfs_find; only a create pays vfs_dirp, so a file never shadows a directory
    if (m == 'r' || m == 'o') return -ENOENT;
    if (vfs_dirp(&k_fs, cp, (uintptr_t) cn)) return -EISDIR;
    int e = vfs_parent_ok(&k_fs, cp, (uintptr_t) cn);
    if (e) return e;
    if ((i = vfs_create(&k_fs, cp, (uintptr_t) cn, false, 0644)) < 0) return -ENOMEM;
    made = true; }
  int fd = k_fd_free();
  struct k_fh *h = k_grab(sizeof *h);
  struct k_source *s = h ? k_source_open(fd) : NULL;   // the grow door; NULL is no memory
  if (!s) {
    k_drop(h);
    // a refused open leaves the tree as it was: a file it minted goes too
    if (made) k_fs.ents[i].live = false, vfs_gc(&k_fs, i);
    return -ENOMEM; }
  // the truncate lands last, past every way this can still fail
  uintptr_t len = 0;
  struct vfs_ent *e = &k_fs.ents[i];
  int vt = k_vt_slot(cp, (uintptr_t) cn);
  if (vt && m == 'r') k_vt_read(i, vt);          // the pen, as of this open
  int ps = m != 'r' ? 0 : k_proc_slot(cp, (uintptr_t) cn);
  if (ps) k_proc_read(i, ps);                    // and the machine, as of this open
  if (m == 'w') e->own = true, e->len = 0, e->ms = k_clock_ms();
  if (m == 'a') len = vfs_size(&k_fs, i);
  e->refs++;
  *h = (struct k_fh) { .i = i, .vt = vt, .refs = 1, .pos = len, .w = m != 'r' };
  *s = (struct k_source) { .readn = ram_readn, .writen = ram_writen,
                           .ready = ram_ready, .close = ram_close, .state = h };
  return fd; }
// open and close are posix.c's, through sys.c's arms: a directory opens as a dents row

// the file nifs: doc/misc/posix.md's shapes exactly, which kore reads in silence
#define k_mode_file 0100000            // (& mode 61440) = 32768: a regular file
#define k_mode_dir  0040000            //                = 16384: a directory
#define k_mode_lnk  0120000            //                = 40960: a symlink

// (stat path) -> (size mtime-ms mode ns) | (); ns is the ms date times a million. ino, nlink,
// uid and dev are sys.c's to invent

// -> 0 on the ramfs; under /mnt/host -ENOSYS, its room being the host's; else k_fs_stat's
int k_fs_statfs(char const *p, uintptr_t pn) {
  char cp[256];
  intptr_t cn;
  if (!k_fs_init()) return -ENOMEM;
  if ((cn = vfs_walk(&k_fs, p, pn, cp, true)) < 0) return (int) cn;
  if (k_hosted(cp, (uintptr_t) cn) >= 0) return -ENOSYS;
  struct k_st t;
  return k_fs_stat(p, pn, &t, true); }

// -> 0 | -ENOENT. fills a struct, not an index: a synthesized directory (the root, a bare
// prefix) has no row
love_noinline int k_fs_stat(char const *p, uintptr_t pn, struct k_st *st, bool follow) {
  char cp[256];
  intptr_t cn;
  if (!k_fs_init()) return -ENOMEM;
  if ((cn = vfs_walk(&k_fs, p, pn, cp, follow)) < 0) return (int) cn;
  *st = (struct k_st) { 0, 0, 0 };
  intptr_t ho = k_hosted(cp, (uintptr_t) cn);
  if (ho >= 0) {
    uintptr_t r[3];
    int e = k_host_stat(cp + ho, (uintptr_t) (cn - ho), r);
    if (!e) *st = (struct k_st) { r[0], r[1], r[2], k_path_ino(cp + ho, (uintptr_t) (cn - ho)), k_dev_host, r[1] };
    return e; }
  int tn = k_pts_num(cp, (uintptr_t) cn);           // a live pty's slave, as its fstat answers
  if (tn >= 0 && k_pts_live((unsigned) tn))
    return *st = (struct k_st) { 0, 0, 0020620, k_path_ino(cp, (uintptr_t) cn), k_dev_con, 0 }, 0;
  int i = vfs_find(&k_fs, cp, (uintptr_t) cn);
  uintptr_t kid;
  // lstat: the link itself, sized by its target as stat(2) has it
  if (!follow && i >= 0 && k_fs.ents[i].to)
    return *st = (struct k_st) { strlen(k_fs.ents[i].to), k_fs.ents[i].ms, k_mode_lnk | 0777,
                                 (uintptr_t) i + 1, k_dev_ram, k_fs.ents[i].ms }, 0;
  if (i >= 0 && !k_fs.ents[i].dir) {
    int vt = k_vt_slot(cp, (uintptr_t) cn);
    if (vt) k_vt_read(i, vt);                        // a size is the pen's, not the last read's
    int ps = k_proc_slot(cp, (uintptr_t) cn);
    if (ps) k_proc_read(i, ps);
    st->size = vfs_size(&k_fs, i), st->ms = k_fs.ents[i].ms, st->ams = k_fs.ents[i].ams,
    st->mode = k_fs.ents[i].mode & 0170000 ? k_fs.ents[i].mode : k_mode_file | k_fs.ents[i].mode; }
  else if (i >= 0) {
    st->mode = k_mode_dir | k_fs.ents[i].mode;     // an explicit directory: its own date,
    st->ms = k_fs.ents[i].ms;                      // or its newest child's if newer
    if (vfs_kids(&k_fs, cp, (uintptr_t) cn, &kid) && kid > st->ms) st->ms = kid; }
  else if (vfs_kids(&k_fs, cp, (uintptr_t) cn, &st->ms) || !cn) st->mode = k_mode_dir | 0755;
  else return -ENOENT;
  st->ino = i >= 0 ? (uintptr_t) i + 1 : k_path_ino(cp, (uintptr_t) cn), st->dev = k_dev_ram;
  if (!st->ams) st->ams = st->ms;
  return 0; }

// directory rows, for sys.c's opendir: a close and a dents cursor (read is EISDIR); the cursor
// is where the next scan starts, the only state between calls
struct k_dh { uintptr_t pn; int at; char p[256]; };
void k_dir_close(int fd) {
 struct k_source *s = k_source(fd);
 if (!s) return;
 k_drop(s->state);
 *s = (struct k_source) {0}; }

// a host directory's whole listing, taken once: a kind byte (d f), the name, a NUL each
struct k_hd { char *b; long n, at, k; uintptr_t pn; char p[256]; };   // p: its path, for fchdir
static void k_hdir_close(int fd) {
 struct k_source *s = k_source(fd);
 if (!s) return;
 struct k_hd *h = s->state;
 if (h) k_drop(h->b), k_drop(h);
 *s = (struct k_source) {0}; }

// a dup of a directory row, the cursor with it; NULL for any other row
void *k_dir_twin(struct k_source const *s) {
 if (s->close == k_dir_close) {
  struct k_dh *h = k_grab(sizeof *h);
  if (h) *h = *(struct k_dh*) s->state;
  return h; }
 if (s->close != k_hdir_close) return NULL;
 struct k_hd const *o = s->state;
 struct k_hd *h = k_grab(sizeof *h);
 char *b = h ? k_grab((uintptr_t) o->n + 1) : NULL;
 if (!b) return k_drop(h), NULL;
 *h = *o, h->b = memcpy(b, o->b, (uintptr_t) o->n);
 return h; }
static long k_host_opendir(char const *p, uintptr_t n, char const *cp, uintptr_t cn) {
 for (long cap = 4096; ; ) {
  char *b = k_grab((uintptr_t) cap);
  if (!b) return -ENOMEM;
  long k = k_host(kh_list, (long) p, (long) n, (long) b, cap, 0);
  if (k < 0) return k_drop(b), k;
  if (k > cap) { k_drop(b); cap = k; continue; }        // the seat said how much room it wants
  int fd = k_fd_free();
  struct k_hd *h = k_grab(sizeof *h);
  struct k_source *s = h ? k_source_open(fd) : NULL;
  if (!s) { k_drop(h), k_drop(b); return -ENOMEM; }
  *h = (struct k_hd) { b, k, 0, 0, cn, {0} };
  memcpy(h->p, cp, cn);
  *s = (struct k_source) { .close = k_hdir_close, .state = h };
  return fd; } }

long k_fs_opendir(char const *p, uintptr_t pn) {
 char cp[256];
 intptr_t cn;
 if (!k_fs_init()) return -ENOMEM;
 if ((cn = vfs_walk(&k_fs, p, pn, cp, true)) < 0) return cn;
 intptr_t ho = k_hosted(cp, (uintptr_t) cn);
 if (ho >= 0) return k_host_opendir(cp + ho, (uintptr_t) (cn - ho), cp, (uintptr_t) cn);
 if (!vfs_dirp(&k_fs, cp, (uintptr_t) cn))
  return vfs_find(&k_fs, cp, (uintptr_t) cn) >= 0 ? -ENOTDIR : -ENOENT;
 int fd = k_fd_free();
 struct k_dh *h = k_grab(sizeof *h);
 struct k_source *s = h ? k_source_open(fd) : NULL;
 if (!s) { k_drop(h); return -ENOMEM; }
 h->pn = (uintptr_t) cn, h->at = 0;
 memcpy(h->p, cp, (uintptr_t) cn);
 *s = (struct k_source) { .close = k_dir_close, .state = h };
 return fd; }

// fchdir(2): the cwd becomes the directory the fd opened, even one since removed
long k_fd_chdir(int fd) {
 if (!k_row_live(fd)) return -EBADF;
 struct k_source *s = k_source(fd);
 char const *p; uintptr_t n;
 if (s->close == k_dir_close) p = ((struct k_dh*) s->state)->p, n = ((struct k_dh*) s->state)->pn;
 else if (s->close == k_hdir_close) p = ((struct k_hd*) s->state)->p, n = ((struct k_hd*) s->state)->pn;
 else return -ENOTDIR;
 memcpy(k_fs.cwd, p, n), k_fs.cwd_n = n;
 return 0; }

// linux_dirent64: 19 header bytes, the name with its NUL, rounded to 8
// linux_dirent64, 64-bit ino and off on every arch
struct k_dent { unsigned long long ino; long long off; unsigned short reclen;
                unsigned char type; char name[]; };
static long k_host_dents(struct k_hd *h, void *buf, long cap) {
 long off = 0;
 while (h->at < h->n) {
  char const *e = h->b + h->at;
  uintptr_t k = strlen(e + 1);
  long rl = (long) ((19 + k + 1 + 7) & ~(uintptr_t) 7);
  if (off + rl > cap) return off ? off : -EINVAL;
  struct k_dent *d = (struct k_dent*) ((char*) buf + off);
  intptr_t ho = k_hosted(h->p, h->pn);
  d->ino = k_kid_ino(h->p + ho, h->pn - (uintptr_t) ho, e + 1, k, true);   // as stat numbers it
  d->off = h->k + 1;
  d->reclen = (unsigned short) rl;
  d->type = e[0] == 'd' ? 4 : 8;                // DT_DIR : DT_REG
  memcpy(d->name, e + 1, k + 1);
  off += rl, h->k++, h->at += (long) k + 2; }
 return off; }
long k_fd_dents(int fd, void *buf, long cap) {
 if (!k_row_live(fd)) return -EBADF;
 struct k_source *s = k_source(fd);
 if (s->close == k_hdir_close) return k_host_dents(s->state, buf, cap);
 if (s->close != k_dir_close) return -ENOTDIR;
 struct k_dh *h = s->state;
 long off = 0;
 char const *e;
 uintptr_t k;
 bool dir;
 for (int cur = h->at, i; (i = vfs_child(&k_fs, h->p, h->pn, &cur, &e, &k, &dir)) >= 0; ) {
  long rl = (long) ((19 + k + 1 + 7) & ~(uintptr_t) 7);
  if (off + rl > cap) return off ? off : -EINVAL;
  struct k_dent *d = (struct k_dent*) ((char*) buf + off);
  d->ino = k_kid_ino(h->p, h->pn, e, k, false);   // as stat numbers it
  d->off = cur;
  d->reclen = (unsigned short) rl;
  d->type = dir ? 4 : k_ent_fifo(i) ? 1 : 8;  // DT_DIR : DT_FIFO : DT_REG
  memcpy(d->name, e, k);
  d->name[k] = 0;
  off += rl;
  h->at = cur; }
 return off; }

// fstat(2): a ramfs handle its entry, a pipe a fifo, a directory row its tree, the boot rows
// a character device; struct stat is sys.c's
long k_fd_stat(int fd, struct k_st *st) {
  if (!k_row_live(fd)) return -EBADF;
  struct k_source *s = k_source(fd);
  int pn;
  *st = (struct k_st) { 0, 0, 0, 1, k_dev_con, 0 };
  int i = s->readn == ram_readn ? ((struct k_fh*) s->state)->i
        : s->close == fifo_close ? ((struct k_fifo*) s->state)->i : -1;
  if (i >= 0) {                                 // a file or a named fifo: its entry
    struct vfs_ent const *e = &k_fs.ents[i];
    *st = (struct k_st) { e->mode & 0170000 ? 0 : vfs_size(&k_fs, i), e->ms,
                          e->mode & 0170000 ? e->mode : k_mode_file | e->mode, (uintptr_t) i + 1, k_dev_ram, e->ams }; }
  else if (s->readn == host_readn) {
    long r[3] = { 0, 0, 0 };
    struct k_hf const *f = s->state;
    long e = k_host(kh_fstat, f->h, (long) r, 0, 0, 0);
    if (e) return e;
    *st = (struct k_st) { (uintptr_t) r[0], (uintptr_t) r[1], (uintptr_t) r[2], f->ino, k_dev_host, 0 }; }
  else if (s->readn == pipe_readn || s->writen == pipe_writen)   // a fifo, both ends one inode
    st->mode = 0010000 | 0600, st->dev = k_dev_pipe, st->ino = ((uintptr_t) s->state >> 4 & 0x3fffffff) | 1;
  else if (s->close == k_hdir_close) {
    struct k_hd const *h = s->state;
    intptr_t ho = k_hosted(h->p, h->pn);
    st->mode = k_mode_dir | 0755, st->dev = k_dev_host;
    st->ino = k_path_ino(h->p + ho, h->pn - (uintptr_t) ho); }
  else if (s->close == k_dir_close) {
    struct k_dh const *h = s->state;
    int j = h->pn ? vfs_find(&k_fs, h->p, h->pn) : -1;
    st->mode = k_mode_dir | (j >= 0 ? k_fs.ents[j].mode : 0755);
    st->ms = j >= 0 ? k_fs.ents[j].ms : 0;
    uintptr_t kid;
    if (vfs_kids(&k_fs, h->p, h->pn, &kid) && kid > st->ms) st->ms = kid;
    st->ino = k_ino(h->p, h->pn), st->dev = k_dev_ram; }
  else if (k_pty_side(fd, &pn) == 2 && pn >= 0) {   // /dev/pts/N, the inode its path's
    char b[12];
    uintptr_t bn = k_pts_path(b, pn);
    st->mode = 0020620, st->ino = k_path_ino(b, bn); }
  else if (k_pty_side(fd, &pn) == 1 && pn >= 0)
    st->mode = 0020666, st->ino = k_ino(k_dptmx, sizeof k_dptmx - 1);
  else st->mode = 0020000 | 0620;               // the console twins: a character device
  if (!st->ams) st->ams = st->ms;
  return 0; }

// what /dev/fd/N names, as linux's readlink spells it: a file's, a fifo's or a directory's
// path, a pipe as pipe:[row], a hosted file host:[row], the console its device -> the
// length, cut to n; or -EBADF
long k_fd_name(int fd, char *b, uintptr_t n) {
  if (!k_row_live(fd)) return -EBADF;
  struct k_source *s = k_source(fd);
  char t[24];
  char const *p = NULL, *tag = NULL;
  uintptr_t pn = 0, k = 0;
  int i = s->readn == ram_readn ? ((struct k_fh*) s->state)->i
        : s->close == fifo_close ? ((struct k_fifo*) s->state)->i : -1;
  if (i >= 0) p = k_fs.ents[i].path, pn = strlen(p);
  else if (s->close == k_dir_close) p = ((struct k_dh*) s->state)->p, pn = ((struct k_dh*) s->state)->pn;
  else if (s->close == k_hdir_close) p = ((struct k_hd*) s->state)->p, pn = ((struct k_hd*) s->state)->pn;
  else if (s->readn == pipe_readn || s->writen == pipe_writen) tag = "pipe:[";
  else if (s->readn == host_readn) tag = "host:[";
  int tn, side = k_pty_side(fd, &tn);
  if (side == 2 && tn >= 0) pn = k_pts_path(t, tn), p = t;
  else if (side == 1 && tn >= 0) p = k_dptmx, pn = sizeof k_dptmx - 1;
  if (p) { if (n) b[k++] = '/'; }               // a canonical path drops its leading slash
  else if (tag) {
    char d[12]; int m = 0;
    unsigned v = (unsigned) fd;
    do d[m++] = (char) ('0' + v % 10); while (v /= 10);
    memcpy(t, tag, 6), pn = 6;
    while (m) t[pn++] = d[--m];
    t[pn++] = ']', p = t; }
  else p = "/dev/console", pn = 12;
  uintptr_t c = pn < n - k ? pn : n - k;
  memcpy(b + k, p, c);
  return (long) (k + c); }

// the writable tree, posix.md's shapes: an effect 0 | -errno | EINVAL on misuse, cwd the string | ()

// k_fs_* take (bytes, len) -> 0 | -errno, the sign sys.c hands out unflipped. love_noinline
// is load-bearing: cp[256] in an lvm's own frame would block its musttail
love_noinline int k_fs_mkdir(char const *p, uintptr_t pn, uintptr_t mode) {
  char cp[256];
  intptr_t cn;
  if (!k_fs_init()) return -ENOMEM;
  if ((cn = vfs_walk(&k_fs, p, pn, cp, false)) < 0) return (int) cn;
  intptr_t ho = k_hosted(cp, (uintptr_t) cn);
  if (ho >= 0) return cn == ho ? -EEXIST : (int) k_host(kh_mkdir, (long) (cp + ho), cn - ho, 0, 0, 0);
  if (vfs_ro(&k_fs, cp, (uintptr_t) cn) || k_img(cp, (uintptr_t) cn)) return -EROFS;
  uintptr_t junk;
  if (!cn || vfs_find(&k_fs, cp, (uintptr_t) cn) >= 0 || vfs_kids(&k_fs, cp, (uintptr_t) cn, &junk))
    return -EEXIST;
  int e = vfs_parent_ok(&k_fs, cp, (uintptr_t) cn);
  if (e) return e;
  return vfs_create(&k_fs, cp, (uintptr_t) cn, true, mode) < 0 ? -ENOMEM : 0; }

// a fifo at p, mode its permission bits; the host's tree takes none
love_noinline int k_fs_mkfifo(char const *p, uintptr_t pn, uintptr_t mode) {
  char cp[256];
  intptr_t cn;
  if (!k_fs_init()) return -ENOMEM;
  if ((cn = vfs_walk(&k_fs, p, pn, cp, false)) < 0) return (int) cn;
  if (k_hosted(cp, (uintptr_t) cn) >= 0) return -EPERM;
  if (vfs_ro(&k_fs, cp, (uintptr_t) cn) || k_img(cp, (uintptr_t) cn) || k_proc_slot(cp, (uintptr_t) cn)
      || k_dev_slot(cp, (uintptr_t) cn)) return -EROFS;
  uintptr_t junk;
  if (!cn || vfs_find(&k_fs, cp, (uintptr_t) cn) >= 0 || vfs_kids(&k_fs, cp, (uintptr_t) cn, &junk))
    return -EEXIST;
  int e = vfs_parent_ok(&k_fs, cp, (uintptr_t) cn);
  if (e) return e;
  int i = vfs_create(&k_fs, cp, (uintptr_t) cn, false, 0010000 | (mode & 07777));
  return i < 0 ? -ENOMEM : 0; }

love_noinline int k_fs_rmdir(char const *p, uintptr_t pn) {
  char cp[256];
  intptr_t cn;
  if (!k_fs_init()) return -ENOMEM;
  if ((cn = vfs_walk(&k_fs, p, pn, cp, false)) < 0) return (int) cn;
  intptr_t ho = k_hosted(cp, (uintptr_t) cn);
  if (ho > (intptr_t) k_mnt_n) return (int) k_host(kh_rmdir, (long) (cp + ho), cn - ho, 0, 0, 0);
  if (vfs_pinned(&k_fs, cp, (uintptr_t) cn)) return -EROFS;
  if (!cn) return -EBUSY;                         // the root stays
  int i = vfs_find(&k_fs, cp, (uintptr_t) cn);
  if (i >= 0 && !k_fs.ents[i].dir) return -ENOTDIR;
  uintptr_t junk;
  if (vfs_kids(&k_fs, cp, (uintptr_t) cn, &junk)) return -ENOTEMPTY;
  if (i < 0) return -ENOENT;
  k_fs.ents[i].live = false;
  vfs_gc(&k_fs, i);
  return 0; }

love_noinline int k_fs_unlink(char const *p, uintptr_t pn) {
  char cp[256];
  intptr_t cn;
  if (!k_fs_init()) return -ENOMEM;
  if ((cn = vfs_walk(&k_fs, p, pn, cp, false)) < 0) return (int) cn;
  intptr_t ho = k_hosted(cp, (uintptr_t) cn);
  if (ho >= 0) return cn == ho ? -EISDIR : (int) k_host(kh_unlink, (long) (cp + ho), cn - ho, 0, 0, 0);
  if (vfs_ro(&k_fs, cp, (uintptr_t) cn) || k_img(cp, (uintptr_t) cn)) return -EROFS;
  int i = cn ? vfs_find(&k_fs, cp, (uintptr_t) cn) : -1;
  if (i < 0) return vfs_dirp(&k_fs, cp, (uintptr_t) cn) ? -EISDIR : -ENOENT;
  if (k_fs.ents[i].dir) return -EISDIR;
  k_fs.ents[i].live = false;                        // an open fd keeps the bytes; the
  vfs_gc(&k_fs, i);                                   // last close frees them
  return 0; }

// the target is stored as given, canonicalized against the link's place only when followed
love_noinline int k_fs_symlink(char const *t, uintptr_t tn, char const *p, uintptr_t pn) {
  char cp[256];
  intptr_t cn;
  if (!k_fs_init()) return -ENOMEM;
  if (!tn || tn >= 256) return -ENAMETOOLONG;
  if ((cn = vfs_walk(&k_fs, p, pn, cp, false)) < 0) return (int) cn;
  if (k_hosted(cp, (uintptr_t) cn) >= 0) return -EPERM;   // the seat keeps no links
  if (vfs_ro(&k_fs, cp, (uintptr_t) cn) || k_img(cp, (uintptr_t) cn)) return -EROFS;
  uintptr_t junk;
  if (!cn || vfs_find(&k_fs, cp, (uintptr_t) cn) >= 0 || vfs_kids(&k_fs, cp, (uintptr_t) cn, &junk))
    return -EEXIST;
  int e = vfs_parent_ok(&k_fs, cp, (uintptr_t) cn);
  if (e) return e;
  char *q = vfs_strdup(&k_fs, t, tn);
  if (!q) return -ENOMEM;
  int i = vfs_create(&k_fs, cp, (uintptr_t) cn, false, 0777);
  if (i < 0) return k_drop(q), -ENOMEM;
  k_fs.ents[i].to = q;
  return 0; }

// (readlink path): the target unfollowed, the byte count back; -EINVAL for a non-link
love_noinline intptr_t k_fs_readlink(char const *p, uintptr_t pn, char *b, uintptr_t n) {
  char cp[256];
  intptr_t cn;
  if (!k_fs_init()) return -ENOMEM;
  if ((cn = vfs_walk(&k_fs, p, pn, cp, false)) < 0) return cn;
  intptr_t ho = k_hosted(cp, (uintptr_t) cn);
  if (ho >= 0) { uintptr_t r[3]; int e = k_host_stat(cp + ho, (uintptr_t) (cn - ho), r); return e ? e : -EINVAL; }
  int i = cn > 0 ? vfs_find(&k_fs, cp, (uintptr_t) cn) : -1;
  if (i < 0) return -ENOENT;
  if (!k_fs.ents[i].to) return -EINVAL;
  uintptr_t tn = strlen(k_fs.ents[i].to);
  if (!n) return -EINVAL;
  if (tn > n) tn = n;                            // readlink(2) truncates and does not say so
  memcpy(b, k_fs.ents[i].to, tn);
  return (intptr_t) tn; }

// (rename old new): a target file is unlinked under it; a directory's copies are staged
// first, so a refusal leaves the tree whole
struct k_ren { struct k_ren *next; int i; char *q; };
love_noinline int k_fs_rename(char const *o, uintptr_t olen,
                                   char const *n, uintptr_t nlen) {
  char op[256], np[256];
  intptr_t on, nn;
  if (!k_fs_init()) return -ENOMEM;
  if ((on = vfs_walk(&k_fs, o, olen, op, false)) < 0) return (int) on;
  if ((nn = vfs_walk(&k_fs, n, nlen, np, false)) < 0) return (int) nn;
  intptr_t ho = k_hosted(op, (uintptr_t) on), hn = k_hosted(np, (uintptr_t) nn);
  if (ho > (intptr_t) k_mnt_n && hn > (intptr_t) k_mnt_n)
    return (int) k_host(kh_rename, (long) (op + ho), on - ho, (long) (np + hn), nn - hn, 0);
  if ((ho > (intptr_t) k_mnt_n) != (hn > (intptr_t) k_mnt_n)) return -EXDEV;   // across the mount
  if (vfs_pinned(&k_fs, op, (uintptr_t) on) || vfs_pinned(&k_fs, np, (uintptr_t) nn)) return -EROFS;
  if (!on) return -EBUSY;                         // the root does not move
  if (on == nn && !memcmp(op, np, (uintptr_t) on)) return 0;           // itself: done
  if (!nn) return -EEXIST;                        // onto the root
  int e = vfs_parent_ok(&k_fs, np, (uintptr_t) nn);
  if (e) return e;
  int si = vfs_find(&k_fs, op, (uintptr_t) on), di = vfs_find(&k_fs, np, (uintptr_t) nn);
  uintptr_t junk;
  bool sdir = si >= 0 ? k_fs.ents[si].dir : vfs_kids(&k_fs, op, (uintptr_t) on, &junk);
  if (si < 0 && !sdir) return -ENOENT;
  // the image goes nowhere, and arrives once: a whole file, none open, while none stands
  if (k_img(op, (uintptr_t) on) || (k_img(np, (uintptr_t) nn) && di >= 0)) return -EROFS;
  if (k_img(np, (uintptr_t) nn) && (sdir || k_fs.ents[si].to)) return -EINVAL;
  if (k_img(np, (uintptr_t) nn) && k_fs.ents[si].refs) return -EBUSY;
  if (!sdir) {
    if (di >= 0 ? k_fs.ents[di].dir : vfs_kids(&k_fs, np, (uintptr_t) nn, &junk))
      return -EISDIR;                             // a file does not land on a directory
    char *q = vfs_strdup(&k_fs, np, (uintptr_t) nn);
    if (!q) return -ENOMEM;
    if (di >= 0) k_fs.ents[di].live = false, vfs_gc(&k_fs, di);
    if (k_fs.ents[si].heap) k_drop((void*) k_fs.ents[si].path);
    k_fs.ents[si].path = q, k_fs.ents[si].heap = true;
    return 0; }
  // the directory lane
  if ((uintptr_t) nn > (uintptr_t) on && !memcmp(np, op, (uintptr_t) on) && np[on] == '/')
    return -EINVAL;                               // never into itself
  if (di >= 0 || vfs_kids(&k_fs, np, (uintptr_t) nn, &junk)) return -EEXIST;
  struct k_ren *st = NULL;
  for (int i = 0; i < k_fs.n; i++) {
    struct vfs_ent const *t = &k_fs.ents[i];
    if (!t->live || !t->path) continue;
    uintptr_t tl = strlen(t->path);
    if (tl < (uintptr_t) on || memcmp(t->path, op, (uintptr_t) on)
        || (tl > (uintptr_t) on && t->path[on] != '/')) continue;
    char *q = k_grab((uintptr_t) nn + tl - (uintptr_t) on + 1);
    struct k_ren *r = q ? k_grab(sizeof *r) : NULL;
    if (!r) {                                    // roll the staging back whole
      k_drop(q);
      while (st) { struct k_ren *x = st; st = st->next; k_drop(x->q), k_drop(x); }
      return -ENOMEM; }
    memcpy(q, np, (uintptr_t) nn);
    memcpy(q + nn, t->path + on, tl - (uintptr_t) on);
    q[(uintptr_t) nn + tl - (uintptr_t) on] = 0;
    *r = (struct k_ren) { st, i, q };
    st = r; }
  while (st) {
    struct vfs_ent *t = &k_fs.ents[st->i];
    if (t->heap) k_drop((void*) t->path);
    t->path = st->q, t->heap = true;
    struct k_ren *x = st;
    st = st->next;
    k_drop(x); }
  return 0; }

love_noinline int k_fs_chdir(char const *p, uintptr_t pn) {
  char cp[256];
  intptr_t cn;
  if (!k_fs_init()) return -ENOMEM;
  if ((cn = vfs_walk(&k_fs, p, pn, cp, true)) < 0) return (int) cn;
  intptr_t ho = k_hosted(cp, (uintptr_t) cn);
  if (ho >= 0) {
    uintptr_t r[3];
    int e = k_host_stat(cp + ho, (uintptr_t) (cn - ho), r);
    if (e) return e;
    if ((r[2] & 0170000) != k_mode_dir) return -ENOTDIR; }
  else if (cn) {
    int i = vfs_find(&k_fs, cp, (uintptr_t) cn);
    if (i >= 0 && !k_fs.ents[i].dir) return -ENOTDIR;
    uintptr_t junk;
    if (i < 0 && !vfs_kids(&k_fs, cp, (uintptr_t) cn, &junk)) return -ENOENT; }
  memcpy(k_fs.cwd, cp, (uintptr_t) cn), k_fs.cwd_n = (uintptr_t) cn;
  return 0; }

// getcwd(2): 0 | -ERANGE
int k_fs_getcwd(char *b, uintptr_t n) {
  if (n < k_fs.cwd_n + 2) return -ERANGE;            // '/' + the seat + the NUL
  b[0] = '/';
  memcpy(b + 1, k_fs.cwd, k_fs.cwd_n);
  b[1 + k_fs.cwd_n] = 0;
  return 0; }

// a process's cwd and the fs's trade places around one of its calls (sys.c)
void k_fs_cwd_swap(char *cwd, uintptr_t *n) {
  char t[sizeof k_fs.cwd];
  uintptr_t tn = k_fs.cwd_n;
  memcpy(t, k_fs.cwd, tn);
  memcpy(k_fs.cwd, cwd, *n), k_fs.cwd_n = *n;
  memcpy(cwd, t, tn), *n = tn; }

// on the entry: a synthesized directory takes either as a no-op, having no row
love_noinline int k_fs_chmod(char const *p, uintptr_t pn, uintptr_t mode) {
  char cp[256];
  intptr_t cn;
  if (!k_fs_init()) return -ENOMEM;
  if ((cn = vfs_walk(&k_fs, p, pn, cp, true)) < 0) return (int) cn;
  intptr_t ho = k_hosted(cp, (uintptr_t) cn);     // the seat keeps no bits or dates of ours:
  if (ho >= 0) { uintptr_t r[3]; return k_host_stat(cp + ho, (uintptr_t) (cn - ho), r); }   // there is all
  if (vfs_ro(&k_fs, cp, (uintptr_t) cn)) return -EROFS;
  int i = vfs_find(&k_fs, cp, (uintptr_t) cn);
  if (i < 0) return vfs_dirp(&k_fs, cp, (uintptr_t) cn) ? 0 : -ENOENT;
  k_fs.ents[i].mode = (k_fs.ents[i].mode & 0170000) | (mode & 07777);   // a fifo stays one
  return 0; }

love_noinline int k_fs_utime(char const *p, uintptr_t pn, uintptr_t ams, uintptr_t ms) {
  char cp[256];
  intptr_t cn;
  if (!k_fs_init()) return -ENOMEM;
  if ((cn = vfs_walk(&k_fs, p, pn, cp, true)) < 0) return (int) cn;
  intptr_t ho = k_hosted(cp, (uintptr_t) cn);     // the seat keeps no bits or dates of ours:
  if (ho >= 0) { uintptr_t r[3]; return k_host_stat(cp + ho, (uintptr_t) (cn - ho), r); }   // there is all
  if (vfs_ro(&k_fs, cp, (uintptr_t) cn)) return -EROFS;
  int i = vfs_find(&k_fs, cp, (uintptr_t) cn);
  if (i < 0) return vfs_dirp(&k_fs, cp, (uintptr_t) cn) ? 0 : -ENOENT;
  if (ams != k_omit) k_fs.ents[i].ams = ams;
  if (ms != k_omit) k_fs.ents[i].ms = ms;
  return 0; }


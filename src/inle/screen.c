// screen.c -- the whole screen for a window, hosted: inle's kpaper kshow kscan kgrab ktext over a
// linux DRM dumb buffer and evdev, and on inle's kernel over its own paper (kwords.c). with no
// card to hold, kpaper answers () and window.l looks for another way.
//   (kpaper 1) -> (w h), the screen held and its inputs open; (kpaper 0) gives it all back
//   (kshow cask y0 y1) -> rows shown: a w x h paper of 0x00rrggbb, rows y0..y1-1, out
//   (kscan _) -> a key's set-1 code (bit 7 the break, 0x100 the extended keys), (how b x y) for
//                the pointer, how 0 press 1 release 2 move, b 0 1 2 left middle right, 64 65 the
//                wheel; () for none
//   (kgrab 1) holds the pointer at the middle, (kgrab 0) lets it go, (kgrab (x y)) puts it there
//   (ktext _) -> the tty's next byte, 0 for none: what the keys type, as the console has it
// one screen a process: its state is the process's, in a static
#include "love.h"
#include "kface.h"
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <termios.h>

// linux's ioctl numbers: dir 1 write 2 read, laid dir<<30 | size<<16 | type<<8 | nr
#define scr_ioc(d, t, nr, sz) ((unsigned long) (d) << 30 | (unsigned long) (sz) << 16 | (unsigned long) (t) << 8 | (nr))
#define scr_iowr(t, nr, sz) scr_ioc(3, t, nr, sz)

// drm_mode.h's structures, as the kernel lays them
struct scr_res { uint64_t fbs, crtcs, conns, encs; uint32_t nfb, ncrtc, nconn, nenc, minw, maxw, minh, maxh; };
struct scr_mode { uint32_t clock; uint16_t hd, hss, hse, ht, hsk, vd, vss, vse, vt, vsc; uint32_t vrefresh, flags, type; char name[32]; };
struct scr_conn { uint64_t encs, modes, props, pvals; uint32_t nmode, nprop, nenc, enc, id, type, typeid, connection, mmw, mmh, subpix, pad; };
struct scr_enc { uint32_t id, type, crtc, crtcs, clones; };
struct scr_crtc { uint64_t conns; uint32_t nconn, id, fb, x, y, gamma, valid; struct scr_mode mode; };
struct scr_dumb { uint32_t h, w, bpp, flags, handle, pitch; uint64_t size; };
struct scr_map { uint32_t handle, pad; uint64_t off; };
struct scr_fbcmd { uint32_t fb, w, h, pitch, bpp, depth, handle; };
struct scr_clip { uint16_t x1, y1, x2, y2; };
struct scr_dirty { uint32_t fb, flags, color, nclip; uint64_t clips; };
#define DRM_GETRES  scr_iowr('d', 0xa0, sizeof(struct scr_res))
#define DRM_GETCRTC scr_iowr('d', 0xa1, sizeof(struct scr_crtc))
#define DRM_SETCRTC scr_iowr('d', 0xa2, sizeof(struct scr_crtc))
#define DRM_GETENC  scr_iowr('d', 0xa6, sizeof(struct scr_enc))
#define DRM_GETCONN scr_iowr('d', 0xa7, sizeof(struct scr_conn))
#define DRM_ADDFB   scr_iowr('d', 0xae, sizeof(struct scr_fbcmd))
#define DRM_RMFB    scr_iowr('d', 0xaf, sizeof(uint32_t))
#define DRM_DIRTYFB scr_iowr('d', 0xb1, sizeof(struct scr_dirty))
#define DRM_MKDUMB  scr_iowr('d', 0xb2, sizeof(struct scr_dumb))
#define DRM_MAPDUMB scr_iowr('d', 0xb3, sizeof(struct scr_map))
#define DRM_RMDUMB  scr_iowr('d', 0xb4, sizeof(uint32_t))
#define DRM_SETMASTER  scr_ioc(0, 'd', 0x1e, 0)
#define DRM_DROPMASTER scr_ioc(0, 'd', 0x1f, 0)
// evdev's: the event bits, an axis's range, and the console's graphics mode
struct scr_abs { int32_t value, min, max, fuzz, flat, res; };
#define EVIOCGBIT(ev, n) scr_ioc(2, 'E', 0x20 + (ev), n)
#define EVIOCGABS(a)     scr_ioc(2, 'E', 0x40 + (a), sizeof(struct scr_abs))
#define KDSETMODE 0x4b3a

enum { scr_nin = 16, scr_evsz = 2 * sizeof(long) + 8 };
static struct {
 int fd, held, grab, kd, tty, armed, nin, in[scr_nin];
 struct termios cooked;
 uint32_t crtc, conn, fb, handle, w, h, pitch;
 uint64_t size;
 uint8_t *px;
 struct scr_crtc saved;
 int32_t vx, vy, amin[scr_nin][2], amax[scr_nin][2];
 uint16_t pq[16][4], kq[64];
 uint8_t pqh, pqt, kqh, kqt; } scr = { .fd = -1 };

static int scr_ioctl(int fd, unsigned long rq, void *a) {
 int r;
 while ((r = ioctl(fd, rq, a)) < 0 && (errno == EINTR || errno == EAGAIN));
 return r; }

static int32_t scr_clamp(int32_t v, uint32_t n) { return v < 0 ? 0 : v >= (int32_t) n ? (int32_t) n - 1 : v; }

// a pointer record; a move over the last one unread takes its place
static void scr_point(uint16_t how, uint16_t b) {
 uint16_t *const l = scr.pq[(scr.pqt - 1) & 15];
 if (how == 2 && scr.pqh != scr.pqt && l[0] == 2) { l[2] = (uint16_t) scr.vx, l[3] = (uint16_t) scr.vy; return; }
 uint8_t const n = (scr.pqt + 1) & 15;
 if (n == scr.pqh) return;
 uint16_t *const p = scr.pq[scr.pqt];
 p[0] = how, p[1] = b, p[2] = (uint16_t) scr.vx, p[3] = (uint16_t) scr.vy, scr.pqt = n; }

static void scr_key(uint16_t c) {
 uint8_t const n = (scr.kqt + 1) & 63;
 if (n != scr.kqh) scr.kq[scr.kqt] = c, scr.kqt = n; }

// evdev's codes below 89 are set-1's own; the extended keys take 0x100
static int scr_set1(unsigned c) {
 static uint16_t const ext[][2] = {
  {96, 0x1c}, {97, 0x1d}, {98, 0x35}, {99, 0x37}, {100, 0x38}, {102, 0x47}, {103, 0x48},
  {104, 0x49}, {105, 0x4b}, {106, 0x4d}, {107, 0x4f}, {108, 0x50}, {109, 0x51}, {110, 0x52},
  {111, 0x53}, {125, 0x5b}, {126, 0x5c}, {127, 0x5d} };
 if (c > 0 && c < 89) return (int) c;
 for (unsigned i = 0; i < sizeof ext / sizeof *ext; i++) if (ext[i][0] == c) return 0x100 | ext[i][1];
 return -1; }

static void scr_event(int i, uint16_t type, uint16_t code, int32_t v) {
 if (type == 1 && code >= 0x110 && code <= 0x112) {
  if (v == 2) return;
  scr_point(v ? 0 : 1, code == 0x110 ? 0 : code == 0x111 ? 2 : 1); }
 else if (type == 1 && code < 0x100) {
  int const s = scr_set1(code);
  if (s >= 0) scr_key((uint16_t) (v ? s : s | 0x80)); }
 else if (type == 2 && code < 2) {
  if (code) scr.vy = scr_clamp(scr.vy + v, scr.h); else scr.vx = scr_clamp(scr.vx + v, scr.w);
  scr_point(2, 3); }
 else if (type == 2 && code == 8 && v) {
  uint16_t const b = v > 0 ? 64 : 65;
  scr_point(0, b), scr_point(1, b); }
 else if (type == 3 && code < 2 && !scr.grab) {
  int32_t const lo = scr.amin[i][code], span = scr.amax[i][code] - lo;
  uint32_t const n = code ? scr.h : scr.w;
  int32_t const p = span > 0 ? (int32_t) ((int64_t) (v - lo) * (int64_t) (n - 1) / span) : 0;
  if (code) scr.vy = scr_clamp(p, scr.h); else scr.vx = scr_clamp(p, scr.w);
  scr_point(2, 3); } }

static void scr_poll(void) {
 unsigned char ev[scr_evsz * 16];
 for (int i = 0; i < scr.nin; i++) {
  ssize_t n;
  while ((n = read(scr.in[i], ev, sizeof ev)) >= (ssize_t) scr_evsz)
   for (ssize_t o = 0; o + (ssize_t) scr_evsz <= n; o += scr_evsz) {
    uint16_t type, code;
    int32_t v;
    memcpy(&type, ev + o + 2 * sizeof(long), 2);
    memcpy(&code, ev + o + 2 * sizeof(long) + 2, 2);
    memcpy(&v, ev + o + 2 * sizeof(long) + 4, 4);
    scr_event(i, type, code, v); } } }

// the event devices that point or type, each with its axes' range
static void scr_inputs(void) {
 char path[24];
 for (int k = 0; k < 32 && scr.nin < scr_nin; k++) {
  memcpy(path, "/dev/input/event", 16);
  int j = 16;
  if (k >= 10) path[j++] = (char) ('0' + k / 10);
  path[j++] = (char) ('0' + k % 10), path[j] = 0;
  int const fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
  if (fd < 0) continue;
  unsigned long bits = 0;
  if (scr_ioctl(fd, EVIOCGBIT(0, sizeof bits), &bits) < 0 || !(bits & (1ul << 1 | 1ul << 2 | 1ul << 3))) { close(fd); continue; }
  int const i = scr.nin++;
  scr.in[i] = fd;
  for (int a = 0; a < 2; a++) {
   struct scr_abs ab = {0};
   scr.amin[i][a] = 0, scr.amax[i][a] = 0;
   if (bits & 1ul << 3 && scr_ioctl(fd, EVIOCGABS(a), &ab) == 0) scr.amin[i][a] = ab.min, scr.amax[i][a] = ab.max; } } }

static void scr_free(void) {
 for (int i = 0; i < scr.nin; i++) close(scr.in[i]);
 scr.nin = 0;
 if (scr.kd) ioctl(0, KDSETMODE, 0), scr.kd = 0;
 if (scr.tty) tcsetattr(0, TCSANOW, &scr.cooked), scr.tty = 0;
 if (scr.fd < 0) return;
 if (scr.saved.id) scr_ioctl(scr.fd, DRM_SETCRTC, &scr.saved);
 if (scr.px) munmap(scr.px, (size_t) scr.size), scr.px = NULL;
 if (scr.fb) scr_ioctl(scr.fd, DRM_RMFB, &scr.fb), scr.fb = 0;
 if (scr.handle) scr_ioctl(scr.fd, DRM_RMDUMB, &scr.handle), scr.handle = 0;
 ioctl(scr.fd, DRM_DROPMASTER, 0);
 close(scr.fd), scr.fd = -1;
 memset(&scr.saved, 0, sizeof scr.saved);
 scr.held = scr.grab = 0; }

static void scr_atexit(void) { scr_free(); }

// the first connected output: its preferred mode on its encoder's crtc, a dumb buffer scanned out
static bool scr_hold(void) {
 if (__love_osv != 1) return false;
 char const *dev = getenv("LOVE_DRI");
 scr.fd = open(dev && *dev ? dev : "/dev/dri/card0", O_RDWR | O_CLOEXEC);
 if (scr.fd < 0) return false;
 ioctl(scr.fd, DRM_SETMASTER, 0);
 struct scr_res r = {0};
 if (scr_ioctl(scr.fd, DRM_GETRES, &r) < 0 || !r.nconn || !r.ncrtc) return false;
 uint32_t conns[32], crtcs[32];
 if (r.nconn > 32) r.nconn = 32;
 if (r.ncrtc > 32) r.ncrtc = 32;
 struct scr_res q = { .crtcs = (uintptr_t) crtcs, .conns = (uintptr_t) conns, .ncrtc = r.ncrtc, .nconn = r.nconn };
 if (scr_ioctl(scr.fd, DRM_GETRES, &q) < 0) return false;
 struct scr_mode modes[64], mode;
 uint32_t encs[16];
 for (uint32_t c = 0; c < q.nconn && !scr.conn; c++) {
  struct scr_conn k = { .id = conns[c] };
  if (scr_ioctl(scr.fd, DRM_GETCONN, &k) < 0 || k.connection != 1 || !k.nmode) continue;
  uint32_t const nm = k.nmode > 64 ? 64 : k.nmode, ne = k.nenc > 16 ? 16 : k.nenc;
  struct scr_conn k2 = { .id = conns[c], .modes = (uintptr_t) modes, .nmode = nm, .encs = (uintptr_t) encs, .nenc = ne };
  if (scr_ioctl(scr.fd, DRM_GETCONN, &k2) < 0 || !k2.nmode) continue;
  uint32_t pick = 0;
  for (uint32_t m = 0; m < (k2.nmode > nm ? nm : k2.nmode); m++) if (modes[m].type & 8) { pick = m; break; }
  mode = modes[pick];
  // its encoder's crtc, or the first the encoder may drive
  uint32_t const eid = k2.enc ? k2.enc : ne ? encs[0] : 0;
  struct scr_enc e = { .id = eid };
  if (!eid || scr_ioctl(scr.fd, DRM_GETENC, &e) < 0) continue;
  uint32_t crtc = e.crtc;
  for (uint32_t j = 0; !crtc && j < q.ncrtc; j++) if (e.crtcs & 1u << j) crtc = crtcs[j];
  if (crtc) scr.conn = conns[c], scr.crtc = crtc; }
 if (!scr.conn) return false;
 struct scr_dumb d = { .h = mode.vd, .w = mode.hd, .bpp = 32 };
 if (scr_ioctl(scr.fd, DRM_MKDUMB, &d) < 0) return false;
 scr.handle = d.handle, scr.pitch = d.pitch, scr.size = d.size, scr.w = mode.hd, scr.h = mode.vd;
 struct scr_fbcmd f = { .w = scr.w, .h = scr.h, .pitch = scr.pitch, .bpp = 32, .depth = 24, .handle = scr.handle };
 if (scr_ioctl(scr.fd, DRM_ADDFB, &f) < 0) return false;
 scr.fb = f.fb;
 struct scr_map mp = { .handle = scr.handle };
 if (scr_ioctl(scr.fd, DRM_MAPDUMB, &mp) < 0) return false;
 void *p = mmap(NULL, (size_t) scr.size, PROT_READ | PROT_WRITE, MAP_SHARED, scr.fd, (off_t) mp.off);
 if (p == MAP_FAILED) return false;
 scr.px = p;
 memset(scr.px, 0, (size_t) scr.size);
 struct scr_crtc old = { .id = scr.crtc };
 if (scr_ioctl(scr.fd, DRM_GETCRTC, &old) == 0) scr.saved = old;
 uint32_t conn = scr.conn;
 struct scr_crtc set = { .conns = (uintptr_t) &conn, .nconn = 1, .id = scr.crtc, .fb = scr.fb, .valid = 1, .mode = mode };
 if (scr_ioctl(scr.fd, DRM_SETCRTC, &set) < 0) return false;
 scr.kd = ioctl(0, KDSETMODE, 1) == 0;
 // the tty raw, so what the keys type comes a byte at a time, unechoed, ^C a byte as on inle
 if (tcgetattr(0, &scr.cooked) == 0) {
  struct termios t = scr.cooked;
  t.c_iflag &= ~(tcflag_t) (IGNBRK | BRKINT | PARMRK | ISTRIP | INLCR | IGNCR | ICRNL | IXON);
  t.c_lflag &= ~(tcflag_t) (ECHO | ECHONL | ICANON | ISIG | IEXTEN);
  t.c_cc[VMIN] = 1, t.c_cc[VTIME] = 0;
  scr.tty = tcsetattr(0, TCSANOW, &t) == 0; }
 scr_inputs();
 scr.vx = (int32_t) scr.w / 2, scr.vy = (int32_t) scr.h / 2;
 scr.pqh = scr.pqt = scr.kqh = scr.kqt = 0;
 if (!scr.armed) scr.armed = 1, atexit(scr_atexit);
 scr.held = 1;
 return true; }

static struct g *scr_charms(struct g *g, intptr_t const *v, int n) {
 if (!ok(g = have(g, n * Width(struct chain)))) return g;
 word l = ZeroPoint;
 for (int i = n - 1; i >= 0; i--)
  l = word(ini_chain((struct chain*) bump(g, Width(struct chain)), putcharm(v[i]), l));
 return g->sp[0] = l, g; }

// inle's paper (kwords.c), asked through its syscall door (sys.c) by the kernel and a process alike
#define scr_kern (__love_osv < 0)
static long scr_k(long n, long a, long b, long c, long d) { return __love_call(n, a, b, c, d, 0, 0); }

love_noinline static struct g *scr_paper(struct g *g) {
 bool const on = charmp(g->sp[0]) && getcharm(g->sp[0]);
 if (scr_kern) {
  intptr_t v[2];
  return scr_k(NR_paper, on, (long) v, 0, 0) > 0 ? scr_charms(g, v, 2) : (g->sp[0] = ZeroPoint, g); }
 if (scr.held || scr.fd >= 0) scr_free();
 if (!on) return g->sp[0] = ZeroPoint, g;
 if (!scr_hold()) return scr_free(), g->sp[0] = ZeroPoint, g;
 intptr_t const v[2] = { scr.w, scr.h };
 return scr_charms(g, v, 2); }

love_noinline static struct g *scr_scan(struct g *g) {
 if (scr_kern) {
  intptr_t v[4];
  long n = scr_k(NR_scan, (long) v, 0, 0, 0);
  return n == 1 ? (g->sp[0] = putcharm(v[0]), g) : n > 1 ? scr_charms(g, v, (int) n) : (g->sp[0] = ZeroPoint, g); }
 if (!scr.held) return g->sp[0] = ZeroPoint, g;
 scr_poll();
 if (scr.pqh != scr.pqt) {
  uint16_t const *p = scr.pq[scr.pqh];
  intptr_t const v[4] = { p[0], p[1], p[2], p[3] };
  scr.pqh = (scr.pqh + 1) & 15;
  return scr_charms(g, v, 4); }
 if (scr.kqh == scr.kqt) return g->sp[0] = ZeroPoint, g;
 uint16_t const c = scr.kq[scr.kqh];
 scr.kqh = (scr.kqh + 1) & 63;
 return g->sp[0] = putcharm(c), g; }

static lvm(lvm_kpaper) { LvmCall(g, scr_paper) }
static lvm(lvm_kscan) { LvmCall(g, scr_scan) }

static lvm(lvm_kshow) {
 uintptr_t n = 0;
 uint8_t const *s = cask_bytes(Sp[0], &n);
 intptr_t y0 = charmp(Sp[1]) ? getcharm(Sp[1]) : 0, y1 = charmp(Sp[2]) ? getcharm(Sp[2]) : 0;
 if (scr_kern) love_musttail return Answerp(2, putcharm(s ? scr_k(NR_show, (long) s, (long) n, y0, y1) : 0));
 if (y0 < 0) y0 = 0;
 if (y1 > (intptr_t) scr.h) y1 = (intptr_t) scr.h;
 if (!scr.held || !s || n != (uintptr_t) scr.w * scr.h * 4 || y1 <= y0) love_musttail return Answerp(2, putcharm(0));
 for (intptr_t y = y0; y < y1; y++)
  memcpy(scr.px + (uintptr_t) y * scr.pitch, s + (uintptr_t) y * scr.w * 4, (size_t) scr.w * 4);
 // a card that scans out from its own memory (virtio, usb) takes the rows when told; the rest refuse
 struct scr_clip c = { 0, (uint16_t) y0, (uint16_t) scr.w, (uint16_t) y1 };
 struct scr_dirty d = { .fb = scr.fb, .nclip = 1, .clips = (uintptr_t) &c };
 ioctl(scr.fd, DRM_DIRTYFB, &d);
 love_musttail return Answerp(2, putcharm(y1 - y0)); }

static lvm(lvm_kgrab) {
 word const a = Sp[0];
 bool const at = chainp(a) && charmp(A(a)) && chainp(B(a)) && charmp(A(B(a))), on = charmp(a) && getcharm(a);
 if (scr_kern)
  love_musttail return Answer(putcharm(scr_k(NR_grab, at ? 2 : on, at ? getcharm(A(a)) : 0, at ? getcharm(A(B(a))) : 0, 0)));
 if (!scr.held) love_musttail return Answer(putcharm(0));
 if (at)
  scr.vx = scr_clamp((int32_t) getcharm(A(a)), scr.w), scr.vy = scr_clamp((int32_t) getcharm(A(B(a))), scr.h);
 else {
  if (on && !scr.grab) scr.vx = (int32_t) scr.w / 2, scr.vy = (int32_t) scr.h / 2;
  scr.grab = on; }
 love_musttail return Answer(putcharm(1)); }

static lvm(lvm_ktext) {
 unsigned char c = 0;
 struct pollfd p = { .fd = 0, .events = POLLIN };
 if (scr_kern) c = (unsigned char) scr_k(NR_text, 0, 0, 0, 0);
 else if (!(scr.held && poll(&p, 1, 0) == 1 && read(0, &c, 1) == 1)) c = 0;
 love_musttail return Answer(putcharm(c)); }

LvDef("kpaper", kpaper, 1, NULL);
LvDef("kshow", kshow, 3, NULL);
LvDef("kscan", kscan, 1, NULL);
LvDef("kgrab", kgrab, 1, NULL);
LvDef("ktext", ktext, 1, NULL);

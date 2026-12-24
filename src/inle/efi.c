// efi.c -- the kernel as the firmware's guest, on x64 and a64: its keys are ConIn's, its files
// the volume's, its disks the firmware's, and kexec is LoadImage. kboot.efi_call is the loader's
// efi_call6
#if defined(__x86_64__) || defined(__aarch64__)
#include <errno.h>
#include <stdint.h>
#include <string.h>
#include "k.h"

// a board's own polled keys, where no firmware holds the console
__attribute__((weak)) void k_kb_board(int room) { (void) room; }

// a guest's keys are ConIn's, the firmware's serial terminal and keyboards alike: a key's
// unicode as utf-8, an arrow, edit key or F6 as the vt sequence the console reads
void k_kb_sync(int room) {
  if (!kboot.efi_st) { k_kb_board(room); return; }
  void **st = kboot.efi_st, **in = st[6];
  static char const *const scan[24] = {
    [1] = "\033[A", [2] = "\033[B", [3] = "\033[C", [4] = "\033[D", [5] = "\033[H", [6] = "\033[F",
    [7] = "\033[2~", [8] = "\033[3~", [9] = "\033[5~", [10] = "\033[6~", [16] = "\033[17~", [23] = "\033" };
  for (struct { uint16_t sc, ch; } key; room >= 5
       && !kboot.efi_call(in[1], (uintptr_t) in, (uintptr_t) &key, 0, 0, 0, 0); ) {
    uint32_t c = key.ch;
    if (c) {
      if (c < 0x80) kq((uint8_t) c), room--;
      else if (c < 0x800) kq((uint8_t) (0xc0 | c >> 6)), kq((uint8_t) (0x80 | (c & 63))), room -= 2;
      else kq((uint8_t) (0xe0 | c >> 12)), kq((uint8_t) (0x80 | (c >> 6 & 63))),
           kq((uint8_t) (0x80 | (c & 63))), room -= 3; }
    else if (key.sc < 24 && scan[key.sc])
      for (char const *s = scan[key.sc]; *s; s++) kq((uint8_t) *s), room--; } }

// a guest's files are the firmware's: the volume it booted us from, '/' its '\\'
typedef uintptr_t (*k_efi_fn)(void *, uintptr_t, uintptr_t, uintptr_t, uintptr_t, uintptr_t, uintptr_t);
static uint8_t const
  lip_g[16] = {0xa1,0x31,0x1b,0x5b,0x62,0x95,0xd2,0x11,0x8e,0x3f,0x00,0xa0,0xc9,0x69,0x72,0x3b},
  dp_g[16]  = {0x91,0x6e,0x57,0x09,0x3f,0x6d,0xd2,0x11,0x8e,0x39,0x00,0xa0,0xc9,0x69,0x72,0x3b},
  sfs_g[16] = {0x22,0x5b,0x4e,0x96,0x59,0x64,0xd2,0x11,0x8e,0x39,0x00,0xa0,0xc9,0x69,0x72,0x3b},
  lf2_g[16] = {0xc1,0xc0,0x06,0x40,0xb3,0xfc,0x3e,0x40,0x99,0x6d,0x4a,0x6c,0x87,0x24,0xe0,0x6d},
  // LINUX_EFI_INITRD_MEDIA_GUID as a vendor media node, and the end: where linux's stub asks
  rd_dp[24] = {4, 3, 20, 0, 0x27,0xe4,0x68,0x55,0xfc,0x68,0x3d,0x4f,0xac,0x74,0xca,0x55,0x52,0x31,0xcc,0x68,
               0x7f, 0xff, 4, 0};

// UCS-2 into w (n + 1 units), nul-terminated
static void k_ucs2(uint8_t *w, char const *p, uintptr_t n) {
  for (uintptr_t i = 0; i <= n; i++) {
    uint16_t c = i < n ? (uint8_t) p[i] : 0;
    if (c == '/') c = '\\';
    w[2 * i] = (uint8_t) c, w[2 * i + 1] = (uint8_t) (c >> 8); } }

// our volume's device handle, or 0
static void *k_efi_vol(void) {
  void **bs = ((void ***) kboot.efi_st)[12], **lip = 0;
  return ((k_efi_fn) kboot.efi_call)(bs[19], (uintptr_t) kboot.efi_image, (uintptr_t) lip_g,
                                     (uintptr_t) &lip, 0, 0, 0) ? 0 : lip[3]; }

// a path on our volume as the firmware takes it: under our own directory (kboot.efi_home)
static uintptr_t k_efi_homed(char const *p, uintptr_t pn, char *o, uintptr_t on) {
  uintptr_t n = 0;
  for (char const *h = kboot.efi_home; *h && n < on; h++) o[n++] = *h;
  if (pn && p[0] != '/' && n < on) o[n++] = '/';
  for (uintptr_t i = 0; i < pn && n < on; i++) o[n++] = p[i];
  return n; }

// (efi-read path), kmain's two halves: the file opened and sized, then read and closed
// (a null buf only closes) -> the size | -errno
long k_efi_open(char const *p, uintptr_t pn, void **fh) {
  if (!kboot.efi_st) return -ENOSYS;
  char hp[320];
  pn = k_efi_homed(p, pn, hp, sizeof hp), p = hp;
  if (pn > 255) return -ENAMETOOLONG;
  void **bs = ((void ***) kboot.efi_st)[12], *vol = k_efi_vol(), **sfs = 0, **root = 0, **f = 0;
  k_efi_fn ec = kboot.efi_call;
  uint8_t name[512];
  k_ucs2(name, p, pn);
  uint64_t n = 0;
  if (!vol || ec(bs[19], (uintptr_t) vol, (uintptr_t) sfs_g, (uintptr_t) &sfs, 0, 0, 0)
      || ec(sfs[1], (uintptr_t) sfs, (uintptr_t) &root, 0, 0, 0, 0)) return -ENODEV;
  uintptr_t r = ec(root[1], (uintptr_t) root, (uintptr_t) &f, (uintptr_t) name, 1, 0, 0);   // read
  ec(root[2], (uintptr_t) root, 0, 0, 0, 0, 0);
  if (r) return -ENOENT;
  // the end's position is the size: SetPosition(~0) goes there
  if (ec(f[7], (uintptr_t) f, ~(uintptr_t) 0, 0, 0, 0, 0) || ec(f[6], (uintptr_t) f, (uintptr_t) &n, 0, 0, 0, 0)
      || ec(f[7], (uintptr_t) f, 0, 0, 0, 0, 0) || n > (uint64_t) INTPTR_MAX)
    return ec(f[2], (uintptr_t) f, 0, 0, 0, 0, 0), -EIO;
  return *fh = f, (long) n; }

long k_efi_read(void *fh, void *buf, uintptr_t n) {
  void **f = fh;
  k_efi_fn ec = kboot.efi_call;
  uintptr_t got = n, r = buf ? ec(f[4], (uintptr_t) f, (uintptr_t) &got, (uintptr_t) buf, 0, 0, 0) : 0;
  ec(f[2], (uintptr_t) f, 0, 0, 0, 0, 0);
  return r || got != n ? -EIO : (long) n; }

// the firmware's disks: every whole medium its BlockIo knows, read and written through its
// DiskIo, which takes any offset and buffer. buffers go over by physical address, which the
// firmware maps one to one and its drivers hand their devices
static uint8_t const
  bio_g[16] = {0x21,0x5b,0x4e,0x96,0x59,0x64,0xd2,0x11,0x8e,0x39,0x00,0xa0,0xc9,0x69,0x72,0x3b},
  dio_g[16] = {0x71,0x51,0x34,0xce,0x0b,0xba,0xd2,0x11,0x8e,0x4f,0x00,0xa0,0xc9,0x69,0x72,0x3b};
#define k_efi_ndisk 16
static struct { void **bio, **dio; } kedisk[k_efi_ndisk];   // laid once at boot, before any thread
static uint32_t kedisk_n;

// a medium's fields: MediaId at 0, MediaPresent 5, LogicalPartition 6, BlockSize 12, LastBlock 24
static uint8_t const *k_efi_media(uint32_t d) { return kedisk[d].bio[1]; }

void k_efi_disk_init(void) {
  if (!kboot.efi_st) return;
  void **bs = ((void ***) kboot.efi_st)[12], **hs = 0;
  k_efi_fn ec = kboot.efi_call;
  uintptr_t n = 0;
  if (ec(bs[39], 2, (uintptr_t) bio_g, 0, (uintptr_t) &n, (uintptr_t) &hs, 0)) return;   // ByProtocol
  for (uintptr_t i = 0; i < n && kedisk_n < k_efi_ndisk; i++) {
    void **bio = 0, **dio = 0;
    if (ec(bs[19], (uintptr_t) hs[i], (uintptr_t) bio_g, (uintptr_t) &bio, 0, 0, 0)
        || ec(bs[19], (uintptr_t) hs[i], (uintptr_t) dio_g, (uintptr_t) &dio, 0, 0, 0)) continue;
    uint8_t const *m = bio[1];
    if (m[6]) continue;                                         // a partition: love reads the table
    kedisk[kedisk_n].bio = bio, kedisk[kedisk_n].dio = dio, kedisk_n++; }
  ec(bs[9], (uintptr_t) hs, 0, 0, 0, 0, 0); }

// in 512-byte sectors, 0 for no disk d or no medium in it
uint64_t k_efi_disk_sectors(uint32_t d) {
  if (d >= kedisk_n) return 0;
  uint8_t const *m = k_efi_media(d);
  return m[5] ? (*(uint64_t const *) (m + 24) + 1) * *(uint32_t const *) (m + 12) / 512 : 0; }

// wr 0 read, 1 write, flushed. -> 0 ok, -1 refused
int k_efi_disk_rw(uint32_t d, uint64_t lba, uint32_t n, void *buf, int wr) {
  uint64_t ns = k_efi_disk_sectors(d);
  if (!ns || lba + n < lba || lba + n > ns) return -1;
  k_efi_fn ec = kboot.efi_call;
  void **dio = kedisk[d].dio, **bio = kedisk[d].bio;
  uintptr_t pa = (uintptr_t) buf - khhdm;
  if (ec(dio[wr ? 2 : 1], (uintptr_t) dio, *(uint32_t const *) k_efi_media(d), lba * 512,
         (uintptr_t) n * 512, pa, 0)) return -1;
  return wr && ec(bio[5], (uintptr_t) bio, 0, 0, 0, 0, 0) ? -1 : 0; }

// the initrd's LoadFile2, as linux's stub calls it: a size asked with no room, then the bytes
struct k_lf2 { void *entry; uintptr_t (*fn)(struct k_lf2 *, void *, uintptr_t, uintptr_t *, void *);
               uint8_t const *b; uintptr_t n; };
static uintptr_t k_lf2_load(struct k_lf2 *l, void *path, uintptr_t boot, uintptr_t *size, void *buf) {
  (void) path, (void) boot;
  if (!size) return 0x8000000000000002ull;                    // EFI_INVALID_PARAMETER
  if (!buf || *size < l->n) return *size = l->n, 0x8000000000000005ull;   // EFI_BUFFER_TOO_SMALL
  memcpy(buf, l->b, l->n);
  return *size = l->n, 0; }

// a device's path, then a file node for p and the end, in pool -> the path | 0
static uint8_t *k_efi_fpath(void *dev, char const *p, uintptr_t pn) {
  void **bs = ((void ***) kboot.efi_st)[12];
  k_efi_fn ec = kboot.efi_call;
  uint8_t *dp = 0, *path = 0;
  if (!dev || pn > 255 || ec(bs[19], (uintptr_t) dev, (uintptr_t) dp_g, (uintptr_t) &dp, 0, 0, 0)) return 0;
  uintptr_t vn = 0;
  while (dp[vn] != 0x7f) vn += (uintptr_t) (dp[vn + 2] | dp[vn + 3] << 8);
  uintptr_t fn = 4 + 2 * (pn + 1), n = vn + fn + 4;
  if (ec(bs[8], 2, n, (uintptr_t) &path, 0, 0, 0)) return 0;   // AllocatePool, LoaderData
  memcpy(path, dp, vn);
  uint8_t *f = path + vn;
  f[0] = 4, f[1] = 4, f[2] = (uint8_t) fn, f[3] = (uint8_t) (fn >> 8);
  k_ucs2(f + 4, p, pn);
  f[fn] = 0x7f, f[fn + 1] = 0xff, f[fn + 2] = 4, f[fn + 3] = 0;
  return path; }

// the firmware's handle for the GPT partition whose unique GUID is g: its device path's hard
// drive node (media 4, 1) carries the GUID at 24, signature type 2 at 41 -> the handle | 0
static void *k_efi_part(uint8_t const *g) {
  void **bs = ((void ***) kboot.efi_st)[12], **hs = 0, *h = 0;
  k_efi_fn ec = kboot.efi_call;
  uintptr_t n = 0;
  if (ec(bs[39], 2, (uintptr_t) bio_g, 0, (uintptr_t) &n, (uintptr_t) &hs, 0)) return 0;
  for (uintptr_t i = 0; i < n && !h; i++) {
    uint8_t *dp = 0;
    if (ec(bs[19], (uintptr_t) hs[i], (uintptr_t) dp_g, (uintptr_t) &dp, 0, 0, 0)) continue;
    for (uintptr_t o = 0; dp[o] != 0x7f && !h; o += (uintptr_t) (dp[o + 2] | dp[o + 3] << 8))
      if (dp[o] == 4 && dp[o + 1] == 1 && (dp[o + 2] | dp[o + 3] << 8) >= 42 && dp[o + 41] == 2
          && !memcmp(dp + o + 24, g, 16)) h = hs[i]; }
  ec(bs[9], (uintptr_t) hs, 0, 0, 0, 0, 0);
  return h; }

// (kexec path cmd) for a guest, and (kexec-initrd path cmd rd): the firmware loads path off our
// own volume and starts it with cmd as its LoadOptions, rd (when given) on linux's initrd device
// path the while. (kexec-image img cmd rd) starts the image's bytes in img instead, read from
// wherever love found them; given g, the unique GUID of the GPT partition they came off, and fp
// their path there, the image's own device path names them, as a loader that finds its partition
// by its LoadedImage's device wants. it answers the status should the image return, a refused load
// -1000 less its EFI status. img's and rd's bytes are love strings': nothing collects until
// StartImage is back
#define k_efi_stk (256 * 1024)
static long k_kexec_any(char const *p, uintptr_t pn, void const *img, uintptr_t in,
                        uint8_t const *g, char const *fp, uintptr_t fpn,
                        char const *cmd, uintptr_t cn, void const *rd, uintptr_t rn) {
  if (!kboot.efi_st) return -ENOSYS;
  void **bs = ((void ***) kboot.efi_st)[12];
  k_efi_fn ec = kboot.efi_call;
  void *h = 0;
  uintptr_t r;
  // the path: a file on our volume, or the image's own on its partition (none when not found)
  char hp[320];
  if (!img) pn = k_efi_homed(p, pn, hp, sizeof hp), p = hp;
  uint8_t *path = img ? (g ? k_efi_fpath(k_efi_part(g), fp, fpn) : 0) : k_efi_fpath(k_efi_vol(), p, pn);
  if (!img && !path) return -ENODEV;
  r = ec(bs[25], 0, (uintptr_t) kboot.efi_image, (uintptr_t) path, (uintptr_t) img, img ? in : 0, (uintptr_t) &h);
  if (path) ec(bs[9], (uintptr_t) path, 0, 0, 0, 0, 0);
  if (r) return -1000 - (long) (r & 0xffff);         // the EFI status, past -errno's range
  // LoadOptions: cmd as UCS-2, nul-terminated, in pool the child may keep
  uint16_t *o = 0;
  void **cl = 0;
  if (!ec(bs[8], 2, 2 * (cn + 1), (uintptr_t) &o, 0, 0, 0)
      && !ec(bs[19], (uintptr_t) h, (uintptr_t) lip_g, (uintptr_t) &cl, 0, 0, 0)) {
    for (uintptr_t i = 0; i < cn; i++) o[i] = (uint8_t) cmd[i];
    o[cn] = 0;
    ((uint32_t *) cl)[12] = (uint32_t) (2 * (cn + 1));
    cl[7] = o; }
  // the initrd's handle: InstallProtocolInterface, native, once for each protocol
  struct k_lf2 lf = {kboot.efi_back, k_lf2_load, rd, rn};
  void *rh = 0;
  if (rd && (ec(bs[16], (uintptr_t) &rh, (uintptr_t) dp_g, 0, (uintptr_t) rd_dp, 0, 0)
             || ec(bs[16], (uintptr_t) &rh, (uintptr_t) lf2_g, 0, (uintptr_t) &lf, 0, 0))) {
    if (rh) ec(bs[18], (uintptr_t) rh, (uintptr_t) dp_g, (uintptr_t) rd_dp, 0, 0, 0);
    return ec(bs[28], (uintptr_t) h, 0, 0, 0, 0, 0), -EBUSY; }   // UnloadImage: one is there already
  // StartImage on a stack of the firmware's, high under 4G: a loader that has left boot services
  // may copy its kernel over low memory, where our stack is (dragonfly's lays it at 2M on)
  uint64_t stk = 0xfffff000ull;
  if (!ec(bs[5], 1, 2, k_efi_stk / 4096, (uintptr_t) &stk, 0, 0)) {   // AllocatePages, MaxAddress
    r = kboot.efi_call_on((void *) (uintptr_t) (stk + k_efi_stk), bs[26], (uintptr_t) h, 0, 0);
    ec(bs[6], (uintptr_t) stk, k_efi_stk / 4096, 0, 0, 0, 0); }        // FreePages
  else r = ec(bs[26], (uintptr_t) h, 0, 0, 0, 0, 0);
  if (rd) ec(bs[18], (uintptr_t) rh, (uintptr_t) lf2_g, (uintptr_t) &lf, 0, 0, 0),
          ec(bs[18], (uintptr_t) rh, (uintptr_t) dp_g, (uintptr_t) rd_dp, 0, 0, 0);
  return (long) r; }

long k_kexec_initrd(char const *p, uintptr_t pn, char const *cmd, uintptr_t cn, void const *rd, uintptr_t rn) {
  return k_kexec_any(p, pn, 0, 0, 0, 0, 0, cmd, cn, rd, rn); }
long k_kexec(char const *p, uintptr_t pn, char const *cmd, uintptr_t cn) {
  return k_kexec_any(p, pn, 0, 0, 0, 0, 0, cmd, cn, 0, 0); }
long k_kexec_image(void const *img, uintptr_t in, uint8_t const *g, char const *fp, uintptr_t fpn,
                   char const *cmd, uintptr_t cn, void const *rd, uintptr_t rn) {
  return in ? k_kexec_any(0, 0, img, in, g, fp, fpn, cmd, cn, rd, rn) : -EINVAL; }
#endif

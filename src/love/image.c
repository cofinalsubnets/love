// image.c -- file I/O around snap.c's stdio-free image codec, which the boards link: stdio
// stops here. bake and dump answer 0 or <0; load answers NULL and the caller boots the egg
#define _GNU_SOURCE
#include "love.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <sys/mman.h>
#include <link.h>

// the scratch beside a bake's target, per process: make -jN bakes one name concurrently
static char *bake_scratch(struct g *g, char const *path) {
  long pid = (long) getpid();
  int n = snprintf(NULL, 0, "%s.bake.%ld", path, pid);
  char *t = n < 0 ? NULL : love_realloc(NULL, (size_t) n + 1);
  if (t) snprintf(t, (size_t) n + 1, "%s.bake.%ld", path, pid);
  return t; }

static uint64_t image_num(unsigned char const *s, uintptr_t a, uintptr_t b, unsigned base) {
  uint64_t v = 0;
  for (; a < b; a++) v = base * v + (uint64_t) (s[a] <= '9' ? s[a] - '0' : (s[a] | 32) - 'a' + 10);
  return v; }

// hot.prof's text -> its rows, (anchor, offset, length) each. a line is "anchor offset length",
// the anchor hex, or "offset length" under the anchor of the line before. *n rows, NULL for none
uint64_t *image_prof(unsigned char const *s, uintptr_t sn, uintptr_t *n) {
  uint64_t *r = NULL, key = 0;
  uintptr_t cap = 0, i = 0;
  *n = 0;
  while (i < sn) {
    uintptr_t t[3][2];
    int k = 0;
    for (;;) {
      while (i < sn && s[i] == ' ') i++;
      if (i >= sn || s[i] == '\n') break;
      uintptr_t a = i;
      while (i < sn && s[i] != ' ' && s[i] != '\n') i++;
      if (k < 3) t[k][0] = a, t[k][1] = i;
      k++; }
    i++;
    if (k != 2 && k != 3) continue;
    if (*n + 1 > cap) {
      uint64_t *u = love_realloc(NULL, 3 * (cap = cap ? 2 * cap : 1024) * sizeof *u);
      if (!u) break;
      if (r) memcpy(u, r, 3 * *n * sizeof *u), love_realloc(r, 0);
      r = u; }
    if (k == 3) key = image_num(s, t[0][0], t[0][1], 16);
    r[3 * *n] = key;
    r[3 * *n + 1] = image_num(s, t[k - 2][0], t[k - 2][1], 10);
    r[3 * *n + 2] = image_num(s, t[k - 1][0], t[k - 1][1], 10);
    ++*n; }
  return r; }

// the one bake to a file. the path is sp[0], a root, read after the dump moves it; noinline
// keeps these buffers out of lvm_bake's frame, which would defeat its tail-jump (make vmret)
love_noinline static int image_put(struct g *g, struct image_opt const *o) {
  uintptr_t len = 0;
  void *buf = image_save2(g, &len, NULL, o);
  if (!buf) return -2;
  char const *path = txt(str(g->sp[0]));          // a love string ends in a NUL
  // beside the target, never on it: a reader mid-write would wake a short image
  char *tmp = bake_scratch(g, path);
  int rc = -4;
  if (tmp) {
    FILE *f = fopen(tmp, "wb");
    rc = !f ? -4 : (fwrite(buf, 1, len, f) == len) ? 0 : -4;
    if (f && fclose(f)) rc = -4;
    if (!rc && rename(tmp, path)) rc = -4;        // atomic: a whole file or none
    if (rc) remove(tmp);
    love_realloc(tmp, 0); }
  return love_realloc(buf, 0), rc; }

// `bake PATH`: the path goes on the stack for image_put; the rc rides g->b
struct g *image_dump(struct g *g, char const *path, struct image_opt const *o) {
  g = strof(g, path);
  if (!ok(g)) return core_of(g)->b = -2, g;
  int rc = image_put(g, o);
  g->sp++;
  return g->b = rc, g; }

// the binary's own heap image (doc/misc/snapshot.md). {1}, not {0}, so it lands in PROGBITS,
// never .bss; the bake grows the section, and this stub only gives it an address
#define ReserveWords 2u
__attribute__((section(".love.image"))) uint64_t baked_image[ReserveWords] = {1};
uintptr_t baked_image_len = ReserveWords * 8u;
// a bake's picked runtime table (archive/srctree.c), laid at the first 8-aligned byte past the image. 0:
// none laid, the linked one stands. in .data, not .bss: the bake patches its file bytes
__attribute__((section(".data"))) uintptr_t baked_rt_len = 0;
unsigned char const *baked_rt(uintptr_t *n) {
  return (*n = baked_rt_len) ? (unsigned char const *) baked_image + ((baked_image_len + 7) & ~(uintptr_t) 7) : NULL; }
// a read past the stub's two words is out of the declaration's bounds, in the section's
#if defined(__GNUC__) && !defined(__clang__) && !defined(__mooncc__)
#pragma GCC diagnostic ignored "-Warray-bounds"
#endif
// an unbaked binary's stub is too short to be an image, and the caller boots the egg
int baked_pick(void const **blob, uintptr_t *blen) {
  return *blob = (void const *) baked_image, *blen = baked_image_len,
         baked_image_len > 0; }

#define BakeScratch (64u << 10)                  // the copy window
// n bytes src@soff -> dst@doff through the window
int bake_move(int src, int dst, uint64_t soff, uint64_t doff, uint64_t n, char *win) {
  for (uint64_t z = 0; z < n; ) {
    size_t w = n - z < BakeScratch ? (size_t)(n - z) : BakeScratch;
    if (pread(src, win, w, (off_t)(soff + z)) != (ssize_t) w) return -6;
    if (pwrite(dst, win, w, (off_t)(doff + z)) != (ssize_t) w) return -6;
    z += w; }
  return 0; }

// out NULL bakes in place, a path writes a copy; bare lays the stub back, an imageless binary
int image_bake(struct g *g, char const *out, int bare, struct image_opt const *o) {
  uint64_t stub[ReserveWords] = {1};
  uintptr_t len = sizeof stub;
  void *buf = bare ? NULL : image_save2(g, &len, NULL, o);
  if (!bare && !buf) return -2;
  // the kernel's PATH_MAX
  char exe[4096];
  if (!host_selfpath(exe, sizeof exe)) return love_realloc(buf, 0), -6;
  char const *to = out ? out : exe;
  char *tmp = bake_scratch(g, to), *win = love_realloc(NULL, BakeScratch);
  struct stat st;
  int rc = -6, src = tmp ? open(exe, O_RDONLY) : -1, dst;
  if (win && src >= 0 && !fstat(src, &st) && (dst = open(tmp, O_RDWR | O_CREAT | O_TRUNC, 0700)) >= 0) {
    // the runtime table: the one picked, else this binary's own laid one carried on
    uintptr_t rn = 0;
    void const *rt = o && o->rtset ? (rn = o->nrt, o->rt) : baked_rt(&rn);
    rc = image_lay(src, dst, bare ? (void const *) stub : buf, len, rt, rn, win);
    if (rc > 0) {
      fprintf(stderr, "love: .image is not laid last -- nowhere to grow the image\n");
      rc = -3; }
    if (!rc && (fchmod(dst, st.st_mode & 07777) || fsync(dst))) rc = -6;
    if (close(dst)) rc = -6;
    if (!rc && rename(tmp, to)) rc = -6;          // a new inode: ETXTBSY-proof
    if (rc) unlink(tmp); }
  if (src >= 0) close(src);
  love_realloc(tmp, 0), love_realloc(win, 0);
  return love_realloc(buf, 0), rc; }

// (bake path): `love wake path ..` boots with every global this one pinned. 1 | ()
// FIXME extend LvmCall macro to handle this.
static lvm(lvm_bake) {
 Pack(g);
 word r = cstrp(g->sp[0]) && !image_put(g, NULL) ? putcharm(1) : zero;
 Unpack(g);
 Sp[0] = r;
 love_musttail return Next(1); }

LvDef("bake", bake, 1, "image");

// why: image_why's answer for a file that does not wake (0 when it is torn past the header)
struct g *image_load(char const *path, int *why) {
  int fd = open(path, O_RDONLY);
  if (fd < 0) return NULL;
  struct stat st;
  struct g *g = NULL;
  if (!fstat(fd, &st) && st.st_size > 0) {        // mapped: no file buffer
    size_t n = (size_t) st.st_size;
    void *buf = mmap(NULL, n, PROT_READ, MAP_PRIVATE, fd, 0);
    if (buf != MAP_FAILED) {
      // older images wear a shebang, padded to a word
      size_t off = 0;
      if (n > 2 && ((char*) buf)[0] == '#' && ((char*) buf)[1] == '!') {
        char *nl = memchr(buf, '\n', n);
        if (nl) off = (size_t)(nl - (char*) buf) + 1; }
      // kept: a woken session keeps the map, so its code and heap chunks wake as first touched
      if (off < n) g = love_image_load((char*) buf + off, (uintptr_t)(n - off), 2);
      if (!g) *why = off < n ? image_why((char*) buf + off, (uintptr_t)(n - off)) : 1, munmap(buf, n); } }
  close(fd);
  return g; }


// the elf writer -- image_lay, the ELF writer
struct bake_at { uintptr_t addr, off; int found; };
static int bake_phdr(struct dl_phdr_info *in, size_t sz, void *d) {
  struct bake_at *b = d;
  for (int i = 0; i < in->dlpi_phnum; i++) {
    const ElfW(Phdr) *p = &in->dlpi_phdr[i];
    uintptr_t lo = in->dlpi_addr + p->p_vaddr;
    if (p->p_type == PT_LOAD && b->addr >= lo && b->addr < lo + p->p_filesz)
      b->off = p->p_offset + (b->addr - lo), b->found = 1; }
  return 1; }                                     // stop after the first object: the main program

// lay the image into .image, which must end the last segment: append where it sits, rewrite
// its one phdr and shdr, fsync, rename. the runtime table, rtlen bytes (0 none), follows it at
// the next 8-aligned byte. 0 done, >0 not laid for growth, <0 a failure
int image_lay(int src, int dst, void const *buf, uintptr_t len, void const *rt, uintptr_t rtlen, char *win) {
  ElfW(Ehdr) eh;
  ElfW(Shdr) *sh = NULL;
  ElfW(Phdr) *ph = NULL;
  char *str = NULL;
  size_t nsh, nph, si = 0, pi;
  uint64_t head, off, cur, al, pad;
  int rc = 1;
  if (pread(src, &eh, sizeof eh, 0) != (ssize_t) sizeof eh) return -6;
  if (memcmp(eh.e_ident, ELFMAG, SELFMAG) || eh.e_ident[EI_CLASS] != (sizeof(void *) == 8 ? ELFCLASS64 : ELFCLASS32)
      || eh.e_shentsize != sizeof *sh || eh.e_phentsize != sizeof *ph
      || eh.e_shnum < 2 || !eh.e_phnum || eh.e_shstrndx >= eh.e_shnum) return 1;
  // baked_image_len patched by the file offset the running phdrs give; a copy shares the head
  struct bake_at bl = { (uintptr_t) &baked_image_len, 0, 0 },
                 br = { (uintptr_t) &baked_rt_len, 0, 0 },
                 bi = { (uintptr_t) baked_image, 0, 0 };        // ..and the blob goes where that symbol reads
  dl_iterate_phdr(bake_phdr, &bl);
  dl_iterate_phdr(bake_phdr, &br);
  dl_iterate_phdr(bake_phdr, &bi);
  if (!(bl.found && br.found && bi.found)) return -5;
  uint64_t lenoff = bl.off, rtoff = br.off, imgoff = bi.off, ilen = (len + 7) & ~(uint64_t) 7, all = rtlen ? ilen + rtlen : len;
  static char const pad0[8];
  nsh = eh.e_shnum, nph = eh.e_phnum;
  sh = love_realloc(NULL, nsh * sizeof *sh), ph = love_realloc(NULL, nph * sizeof *ph);
  if (!sh || !ph) { rc = -6; goto out; }
  if (pread(src, sh, nsh * sizeof *sh, (off_t) eh.e_shoff) != (ssize_t)(nsh * sizeof *sh)
      || pread(src, ph, nph * sizeof *ph, (off_t) eh.e_phoff) != (ssize_t)(nph * sizeof *ph))
    { rc = -6; goto out; }
  if (!(str = love_realloc(NULL, sh[eh.e_shstrndx].sh_size + 1))) { rc = -6; goto out; }
  if (pread(src, str, sh[eh.e_shstrndx].sh_size, (off_t) sh[eh.e_shstrndx].sh_offset)
      != (ssize_t) sh[eh.e_shstrndx].sh_size) { rc = -6; goto out; }
  str[sh[eh.e_shstrndx].sh_size] = 0;
  for (size_t i = 1; i < nsh; i++)
    if (sh[i].sh_name < sh[eh.e_shstrndx].sh_size && !strcmp(str + sh[i].sh_name, ".love.image")) { si = i; break; }
  if (!si) goto out;                              // no .image section at all
  // where the section sits, so offset/vaddr congruence is inherited: nothing allocated above it
  off = sh[si].sh_offset;
  for (size_t i = 1; i < nsh; i++) {
    if (i == si || sh[i].sh_type == SHT_NOBITS || !(sh[i].sh_flags & SHF_ALLOC)) continue;
    if (sh[i].sh_addr > sh[si].sh_addr || sh[i].sh_offset > off) goto out; }
  for (pi = 0; pi < nph; pi++)
    if (ph[pi].p_type == PT_LOAD && ph[pi].p_vaddr <= sh[si].sh_addr
        && sh[si].sh_addr + sh[si].sh_size == ph[pi].p_vaddr + ph[pi].p_memsz) break;
  if (pi == nph) goto out;                        // .image does not end a segment: not the tail
  for (size_t i = 0; i < nph; i++)                // ..and no other segment lives above it
    if (i != pi && ph[i].p_type == PT_LOAD && ph[i].p_vaddr > ph[pi].p_vaddr) goto out;
  // the blob goes at baked_image, not the section's start: pad is alignment a link may lay
  // before the symbol, and the two records below carry it
  if (imgoff < off || imgoff - off >= sh[si].sh_size) goto out;   // the symbol is not in the section
  pad = imgoff - off;
  head = imgoff;                                  // everything below the blob stays put, byte for byte
  al = sh[si].sh_addr - ph[pi].p_vaddr;           // the image's own start within its segment
  if ((rc = bake_move(src, dst, 0, 0, head, win))) goto out;
  if (pwrite(dst, buf, len, (off_t) imgoff) != (ssize_t) len
      || (rtlen && (pwrite(dst, pad0, ilen - len, (off_t)(imgoff + len)) != (ssize_t)(ilen - len)
                    || pwrite(dst, rt, rtlen, (off_t)(imgoff + ilen)) != (ssize_t) rtlen))) { rc = -6; goto out; }
  cur = imgoff + all;
  for (size_t i = 1; i < nsh; i++) {              // the non-allocated tail, relaid past the blob
    uint64_t a;
    if (i == si || sh[i].sh_type == SHT_NOBITS || (sh[i].sh_flags & SHF_ALLOC)) continue;
    if (sh[i].sh_offset < head) continue;         // it rode along inside the head
    a = sh[i].sh_addralign ? sh[i].sh_addralign : 1;
    cur = (cur + a - 1) / a * a;
    if ((rc = bake_move(src, dst, sh[i].sh_offset, cur, sh[i].sh_size, win))) goto out;
    sh[i].sh_offset = cur;
    cur += sh[i].sh_size; }
  sh[si].sh_size = pad + all;                     // the two records that now describe the image
  ph[pi].p_filesz = ph[pi].p_memsz = al + pad + all;   // .image ends the segment, so its growth is the segment's
  eh.e_shoff = cur = (cur + 7) & ~(uint64_t) 7;
  if (pwrite(dst, sh, nsh * sizeof *sh, (off_t) cur) != (ssize_t)(nsh * sizeof *sh)
      || pwrite(dst, ph, nph * sizeof *ph, (off_t) eh.e_phoff) != (ssize_t)(nph * sizeof *ph)
      || pwrite(dst, &eh, sizeof eh, 0) != (ssize_t) sizeof eh
      || pwrite(dst, &len, sizeof len, (off_t) lenoff) != (ssize_t) sizeof len     // baked_image_len: what main.c hands the codec
      || pwrite(dst, &rtlen, sizeof rtlen, (off_t) rtoff) != (ssize_t) sizeof rtlen) rc = -6;
 out:
  love_realloc(sh, 0), love_realloc(ph, 0), love_realloc(str, 0);
  return rc; }

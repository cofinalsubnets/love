// elfbake.c -- image_lay, the ELF writer
#define _GNU_SOURCE
#include "love.h"
#include <string.h>
#include <unistd.h>
#include <link.h>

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

// bz_types.h -- bzip2's structs, for bz_gen.h after the sizes it lays. bz.l's specs read their
// arrays, and bz_gen.h holds each length to the spec's
#pragma once

struct bz_w { uint8_t *p; uintptr_t on, oc; uint64_t acc; unsigned k; int bad, big, fix; };   // fix: p is the caller's, never grown
struct bz_r { const uint8_t *p; uintptr_t i, n; uint64_t acc; unsigned k; };
struct bz_tab {
 uint16_t fast[1024];                            // sym << 5 | len, or 0 past the root
 uint32_t limit[22], base[22]; uint16_t perm[258]; unsigned maxl; };
struct bz_d {
 uint32_t tt[BZ_TN]; struct bz_tab tab[6]; uint8_t sel[BZ_MAXSEL]; uint32_t crct[256];
 uint32_t cnt[256], cf[256], alpha, ns, nb, bc, want, p, u, crc, same; int last;
 uint8_t seq[256], yy[256], len[258], pos[6]; };

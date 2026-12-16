// bytes -- words off unaligned byte runs, either order, and the msb-first crc-32 step.
// the caller owns the bound: each reads its full width
#pragma once
#include "love.h"

static love_inline uint32_t ld16be(uint8_t const *p) { return (uint32_t) p[0] << 8 | p[1]; }
static love_inline uint32_t ld32be(uint8_t const *p) {
 return (uint32_t) p[0] << 24 | (uint32_t) p[1] << 16 | (uint32_t) p[2] << 8 | p[3]; }
static love_inline uint64_t ld64be(uint8_t const *p) { return (uint64_t) ld32be(p) << 32 | ld32be(p + 4); }
static love_inline void st32be(uint8_t *p, uint32_t v) {
 p[0] = (uint8_t) (v >> 24), p[1] = (uint8_t) (v >> 16), p[2] = (uint8_t) (v >> 8), p[3] = (uint8_t) v; }
static love_inline uint32_t ld16le(uint8_t const *p) { return p[0] | (uint32_t) p[1] << 8; }
static love_inline uint32_t ld24le(uint8_t const *p) { return ld16le(p) | (uint32_t) p[2] << 16; }
static love_inline uint32_t ld32le(uint8_t const *p) { return ld24le(p) | (uint32_t) p[3] << 24; }
static love_inline uint64_t ld64le(uint8_t const *p) { return (uint64_t) ld32le(p + 4) << 32 | ld32le(p); }
static love_inline void st64be(uint8_t *p, uint64_t v) { st32be(p, (uint32_t) (v >> 32)), st32be(p + 4, (uint32_t) v); }
static love_inline void st16le(uint8_t *p, uint32_t v) { p[0] = (uint8_t) v, p[1] = (uint8_t) (v >> 8); }
static love_inline void st32le(uint8_t *p, uint32_t v) { st16le(p, v & 0xffff), st16le(p + 2, v >> 16); }
static love_inline void st64le(uint8_t *p, uint64_t v) { st32le(p, (uint32_t) v), st32le(p + 4, (uint32_t) (v >> 32)); }

// one unaligned load where the machine takes it: mooncc lays a byte gather as eight loads. runs
// may overlap part way (a match under 16 back), which gcc assumes two struct accesses never do
#if defined(__x86_64__) || defined(__aarch64__)
#define wideld 1
#if defined(__mooncc__)
struct u64u { uint64_t v; } __attribute__((packed, aligned(1)));
#define ld64(p) (((struct u64u const*)(p))->v)
#define st64(p, x) (((struct u64u*)(p))->v = (x))
#else
static love_inline uint64_t ld64(void const *p) { uint64_t v; __builtin_memcpy(&v, p, 8); return v; }
static love_inline void st64(void *p, uint64_t x) { __builtin_memcpy(p, &x, 8); }
#endif
#else
#define wideld 0
#endif

// a byte into the msb-first register, polynomial 0x04c11db7 (not reflected)
static love_inline uint32_t crc_msb(uint32_t c, uint8_t b) {
 c ^= (uint32_t) b << 24;
 for (int k = 0; k < 8; k++) c = (c & 0x80000000u) ? (c << 1) ^ 0x04c11db7u : c << 1;
 return c; }

// sha-256 over runs fed in turn, for C that needs the digest itself (hash.c keeps the rounds)
struct sha256s { uint32_t h[8]; uint64_t n; unsigned r; uint8_t b[64]; };
void sha256s_init(struct sha256s *s);
void sha256s_feed(struct sha256s *s, void const *p, uintptr_t n);
void sha256s_done(struct sha256s *s, uint8_t out[32]);

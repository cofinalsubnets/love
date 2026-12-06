/* a word gathered a byte at a time, each way round and through the casts a loader's helpers
 * leave, held to a loop no compiler reads as one load, at every alignment; then the trees that
 * are not a word. the answer is the first form that disagrees */
#include <stdint.h>
typedef unsigned char u8;
typedef unsigned short u16;
typedef uint32_t u32;
typedef unsigned long long u64;

static volatile u32 seed = 0x9e3779b9u;

static u64 le(const volatile u8 *p, int n) { u64 v = 0; for (int i = n; i--;) v = v << 8 | p[i]; return v; }
static u64 be(const volatile u8 *p, int n) { u64 v = 0; for (int i = 0; i < n; i++) v = v << 8 | p[i]; return v; }

static inline u32 ld16le(const u8 *p) { return p[0] | (u32) p[1] << 8; }
static inline u32 ld24le(const u8 *p) { return ld16le(p) | (u32) p[2] << 16; }
static inline u32 ld32le(const u8 *p) { return ld24le(p) | (u32) p[3] << 24; }
static inline u64 ld64le(const u8 *p) { return (u64) ld32le(p + 4) << 32 | ld32le(p); }
static inline u32 ld16be(const u8 *p) { return (u32) p[0] << 8 | p[1]; }
static inline u32 ld32be(const u8 *p) { return (u32) p[0] << 24 | (u32) p[1] << 16 | (u32) p[2] << 8 | p[3]; }
static inline u64 ld64be(const u8 *p) { return (u64) ld32be(p) << 32 | ld32be(p + 4); }

static u64 le8(const u8 *p) {
  return (u64) p[0] | (u64) p[1] << 8 | (u64) p[2] << 16 | (u64) p[3] << 24
       | (u64) p[4] << 32 | (u64) p[5] << 40 | (u64) p[6] << 48 | (u64) p[7] << 56; }
static u64 be8(const u8 *p) {
  return (u64) p[0] << 56 | (u64) p[1] << 48 | (u64) p[2] << 40 | (u64) p[3] << 32
       | (u64) p[4] << 24 | (u64) p[5] << 16 | (u64) p[6] << 8 | (u64) p[7]; }
static u32 off4(const u8 *p) { return (u32) p[5] | (u32) p[6] << 8 | (u32) p[7] << 16 | (u32) p[8] << 24; }
static u32 back4(const u8 *p) { return (u32) p[3] << 24 | p[0] | (u32) p[2] << 16 | (u32) p[1] << 8; }
static u16 short2(const u8 *p) { return (u16) (p[0] | (u16) p[1] << 8); }
static u64 wide4(const u8 *p) { return (u64) p[0] | (u64) p[1] << 8 | (u64) p[2] << 16 | (u64) p[3] << 24; }
static u32 mixed(const u8 *p, u32 f) { return ld32le(p) ^ f | f << 3; }

/* not a word: three bytes, a hole, a byte twice, two bases, a cast that drops a byte, one that
 * carries a sign up, a shift that pushes a byte off the top */
static u32 three(const u8 *p) { return ld24le(p); }
static u32 hole(const u8 *p) { return (u32) p[0] | (u32) p[1] << 8 | (u32) p[2] << 16 | (u32) p[4] << 24; }
static u32 twice(const u8 *p) { return (u32) p[0] | (u32) p[0] << 8 | (u32) p[2] << 16 | (u32) p[3] << 24; }
static u32 bases(const u8 *p, const u8 *q) { return (u32) p[0] | (u32) q[1] << 8 | (u32) p[2] << 16 | (u32) p[3] << 24; }
static u32 drops(const u8 *p) { return (u16) ((u32) p[0] | (u32) p[1] << 8 | (u32) p[2] << 16) | (u32) p[3] << 24; }
static u64 signs(const u8 *p) { return (u64) (long long) (int32_t) ld32le(p) | (u64) p[4] << 32; }
static u32 spills(const u8 *p) { return (u16) ((u16) p[0] << 12) | (u32) p[1] << 16 | (u32) p[2] << 24 | (u32) p[3] << 8; }
static u32 askew(const u8 *p) { return (u32) p[0] | (u32) p[1] << 8 | (u32) p[2] << 24 | (u32) p[3] << 16; }

int main(void) {
  u8 b[32];
  u32 x = seed;
  for (int i = 0; i < 32; i++) { x = x * 1664525u + 1013904223u; b[i] = (u8) (x >> 24 | (i % 3 == 0 ? 0x80 : 0)); }
  for (int k = 0; k < 8; k++) {
    const u8 *p = b + k;
    if (ld16le(p) != le(p, 2)) return 1;
    if (ld32le(p) != le(p, 4)) return 2;
    if (ld64le(p) != le(p, 8)) return 3;
    if (ld16be(p) != be(p, 2)) return 4;
    if (ld32be(p) != be(p, 4)) return 5;
    if (ld64be(p) != be(p, 8)) return 6;
    if (le8(p) != le(p, 8)) return 7;
    if (be8(p) != be(p, 8)) return 8;
    if (off4(p) != le(p + 5, 4)) return 9;
    if (back4(p) != le(p, 4)) return 10;
    if (short2(p) != le(p, 2)) return 11;
    if (wide4(p) != le(p, 4)) return 12;
    if (mixed(p, k) != (((u32) le(p, 4) ^ (u32) k) | (u32) k << 3)) return 13;
    if (ld32le(p + 4 * k) != le(p + 4 * k, 4)) return 14;
    if (three(p) != le(p, 3)) return 20;
    if (hole(p) != (le(p, 3) | (u32) p[4] << 24)) return 21;
    if (twice(p) != ((u32) (le(p, 4) & 0xffff00ffu) | (u32) p[0] << 8)) return 22;
    if (bases(p, b) != ((u32) (le(p, 4) & 0xffff00ffu) | (u32) b[1] << 8)) return 23;
    if (drops(p) != (le(p, 2) | (u32) p[3] << 24)) return 24;
    { u64 w = le(p, 4); if (w & 0x80000000u) w |= 0xffffffff00000000ull;
      if (signs(p) != (w | (u64) p[4] << 32)) return 25; }
    if (spills(p) != (((u32) (p[0] & 15) << 12) | (u32) p[1] << 16 | (u32) p[2] << 24 | (u32) p[3] << 8)) return 26;
    if (askew(p) != ((u32) le(p, 2) | (u32) p[2] << 24 | (u32) p[3] << 16)) return 27;
  }
  return 0;
}

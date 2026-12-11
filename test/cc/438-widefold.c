/* 64-bit compares of known values fold whole, through every word of a chain, signed and not;
   a shift, product or quotient of two literals is its value; a word or less read off a wide
   global loads its low word alone, at either byte order, a volatile one every word; a literal's
   complement past long wraps */
#include <stdint.h>

int64_t g64;
uint64_t u64;
volatile int64_t v64;
static int64_t s64;

static volatile int vz = 0, v3 = 3;
static uint32_t h = 2166136261u;
static void mix(int64_t x) { h = (h ^ (uint32_t) x ^ (uint32_t) (x >> 32)) * 16777619u; }

__attribute__((noinline)) static int32_t cmps(void) {
  int64_t a = 5, b = 7, n = -1, big = 0x100000000LL, nb = -0x100000001LL;
  uint64_t ua = 1ULL << 40, ub = 0xffffffff00000000ULL;
  int32_t r = 0;
  r = r * 2 + (a < b); r = r * 2 + (n < a); r = r * 2 + (big > a); r = r * 2 + (nb < n);
  r = r * 2 + (ua == (1ULL << 40)); r = r * 2 + (ub > ua); r = r * 2 + ((uint64_t) n > ub);
  r = r * 2 + (big != 0x100000000LL); r = r * 2 + (nb >= big); r = r * 2 + (ua <= 0xffffffffULL);
  return r;
}
__attribute__((noinline)) static int64_t sel(int32_t c) {
  int64_t k = 0x123456789LL, j = -0x123456789LL;
  int64_t x = k > j ? c + 1 : c - 1;
  if (j < -k) x += 100;
  if (k != 0x123456789LL) x += 1000;
  return x;
}
__attribute__((noinline)) static uint64_t lits(void) {
  return (1ULL << 40) + (3ULL << 62) + ((uint64_t) -1 >> 7) + 0x10000000LL * 0x100
         + (-0x7000000000LL / 7) + (0x7000000001LL % 1000) + (5LL << 0);
}
/* a folded literal's complement or negation past long wraps to the word */
__attribute__((noinline)) static uint64_t top(uint64_t x) { return (x & ~(1ULL << 63)) + -(1ULL << 63) + ~(1ULL << 62); }
__attribute__((noinline)) static int32_t lo32(void) { return (int32_t) g64; }
__attribute__((noinline)) static uint8_t lo8(void) { return (uint8_t) u64; }
__attribute__((noinline)) static int16_t lo16(void) { return (int16_t) s64; }
__attribute__((noinline)) static int32_t vlo(void) { return (int32_t) v64; }
__attribute__((noinline)) static int32_t blk(int32_t k) { static int64_t x; x += k * 0x100000001LL; return (int32_t) x; }

int main(void) {
  g64 = 0x1234567887654321LL; u64 = 0xfedcba98765432a5ULL; s64 = -0x00ff00ff00ff8001LL;
  v64 = 0x7fffffff80000005LL;
  mix(cmps()); mix(sel(v3)); mix(sel(-v3)); mix((int64_t) lits()); mix((int64_t) top(u64));
  mix(lo32()); mix(lo8()); mix(lo16()); mix(vlo());
  blk(v3); mix(blk(v3 + 1)); mix(vz);
  return (h ^ h >> 8 ^ h >> 16) & 255;
}

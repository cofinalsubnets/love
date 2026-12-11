/* reads of const globals at constant places fold to their bytes, whatever their width, sign or
   byte order, a local of the same name reads its own; and the folds after them: an op over known
   values, an identity, a select or branch whose arms agree, a value written again before a read */
#include <stdint.h>

struct rec { signed char c; unsigned short u; int i; const char *s; };
struct box { int n; struct rec r[2]; };

static const signed char sc[3] = {-5, 7, -128};
static const unsigned short us[2] = {65535, 40000};
static const int ti[2][3] = {{1, -2, 3}, {-400, 500, -600}};
static const struct box bx = {3, {{-9, 60000, -30000, "ab"}, {100, 1, 2, 0}}};
static const char msg[] = "zfold";
static const _Bool fl[2] = {1, 0};
const int ext[2] = {11, -13};
static const volatile int cv = 77;
static const int shadow[2] = {1000, 2000};
static const long lg[2] = {-70000, 123456};
static const unsigned long ul = 3000000000UL;

static volatile int vz = 0, vo = 1, v5 = 5;
static uint32_t h = 2166136261u;
static void mix(long long x) { h = (h ^ (uint32_t) x ^ (uint32_t) (x >> 32)) * 16777619u; }

__attribute__((noinline)) static int reads(void) {
  return sc[0] + sc[2] + us[0] % 1000 + us[1] / 7 + ti[1][2] + ti[0][1] + bx.n + bx.r[0].c + bx.r[0].u % 77
         + bx.r[0].i + bx.r[1].i + msg[1] + fl[0] - fl[1] + ext[1];
}
__attribute__((noinline)) static long longs(void) { return lg[0] / 7 + lg[1] + (long) (ul / 1000) + (lg[0] < 0); }
__attribute__((noinline)) static int local(int k) { int shadow[2] = {k, k + 1}; return shadow[1] * 3; }
__attribute__((noinline)) static int vol(void) { return cv; }
__attribute__((noinline)) static int mixed(int i) { return ti[1][i & 1] + ti[0][2] * sc[1]; }
__attribute__((noinline)) static int ident(int x) {
  return (x & 0) + (x | 0) + (x + 0) - (x * 1) + (x * 0) + (x ^ 0) + (0 + x) + (1 * x);
}
__attribute__((noinline)) static int sum(void) { int s = 0; for (int i = 0; i < 4; i++) s += i * 3; return s; }
__attribute__((noinline)) static int same(int c) { int x = c ? 9 : 9; int y = 4; if (c) y = 4; return x * y; }
__attribute__((noinline)) static int again(int c) { int t = 3; t = 5; t = c + t; return t; }
/* a known value a builtin's kit or an asm writes in place keeps no stale literal */
#define K(nm, ty, v, e) __attribute__((noinline)) static long long nm(void) { ty w = v; return (long long) (e) + 1; }
K(k1, unsigned, 0x1234u, __builtin_clz(w) - 8 * (int) sizeof w)
K(k2, unsigned long long, 0x123456789ull, __builtin_clzll(w))
K(k3, unsigned, 0x1200u, __builtin_ctz(w))
#ifndef __arm__                          /* mooncc's 32-bit arm lays no ctzll of a variable */
K(k4, unsigned long long, 0x1234000000ull, __builtin_ctzll(w))
#else
K(k4, unsigned, 0x34000000u, __builtin_ctz(w))
#endif
K(k5, uint32_t, 0x11223344u, __builtin_bswap32(w))
K(k6, uint64_t, 0x0102030405060708ull, __builtin_bswap64(w))
K(k7, uint16_t, 0x1234u, __builtin_bswap16(w))
K(k8, unsigned, 0xf0f0u, __builtin_popcount(w))
K(k9, unsigned long long, 0xf0f0f0f0f0ull, __builtin_popcountll(w))
K(k10, unsigned, 0x1234u, __builtin_parity(w))
K(k11, int, 0x10, __builtin_ffs(w))
#ifdef __x86_64__
__attribute__((noinline)) static long long k12(void) { long long w = 5; __asm__("add $3, %0" : "+r"(w)); return w + 1; }
#else
static long long k12(void) { return 9; }
#endif

int main(void) {
  mix(reads()); mix(local(v5)); mix(local(-v5)); mix(vol()); mix(shadow[vo]);
  mix(mixed(vz)); mix(mixed(vo)); mix(ident(v5)); mix(ident(-v5)); mix(sum());
  mix(same(vz)); mix(same(vo)); mix(again(v5)); mix(bx.r[0].s[1]); mix(longs());
  mix(k1()); mix(k2()); mix(k3()); mix(k4()); mix(k5()); mix(k6()); mix(k7()); mix(k8()); mix(k9()); mix(k10()); mix(k11()); mix(k12());
  return (h ^ h >> 8 ^ h >> 16) & 255;
}

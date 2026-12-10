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

int main(void) {
  mix(reads()); mix(local(v5)); mix(local(-v5)); mix(vol()); mix(shadow[vo]);
  mix(mixed(vz)); mix(mixed(vo)); mix(ident(v5)); mix(ident(-v5)); mix(sum());
  mix(same(vz)); mix(same(vo)); mix(again(v5)); mix(bx.r[0].s[1]); mix(longs());
  return (h ^ h >> 8 ^ h >> 16) & 255;
}

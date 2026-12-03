/* the bit builtins at run time, each width held to a plain loop over values no fold sees: a
 * bit per family that disagrees, so any int width answers 0. 407 holds long long's ctz and ffs */
typedef unsigned long long u64;

static volatile u64 seed = 0x9e3779b97f4a7c15ULL;

static int pc(u64 x) { int n = 0; for (; x; x >>= 1) n += x & 1; return n; }
static int cz(u64 x, int w) { int n = 0; while (n < w && !(x >> (w - 1 - n) & 1)) n++; return n; }
static int tz(u64 x) { int n = 0; while (!(x >> n & 1)) n++; return n; }
static int fs(u64 x) { return x ? tz(x) + 1 : 0; }
static u64 sw(u64 x, int n) { u64 r = 0; for (int i = 0; i < n; i++) r = r << 8 | (x >> 8 * i & 255); return r; }

int main(void) {
  int iw = sizeof(unsigned) * 8, lw = sizeof(unsigned long) * 8, bad = 0;
  u64 x = seed;
  for (int i = 0; i < 48; i++) {
    x = x * 6364136223846793005ULL + 1442695040888963407ULL;
    u64 y = x >> i % 64;
    if (i % 7 == 3) y &= 0xffff0000ULL;
    if (i == 5) y = 1ULL << 63;
    unsigned u = (unsigned) y; unsigned long l = (unsigned long) (y >> 5), w = y >> 3 & 0xffffffffUL;
    unsigned short h = (unsigned short) y;
    if (u) bad |= (__builtin_clz(u) != cz(u, iw) || __builtin_ctz(u) != tz(u)) << 0;
    if (l) bad |= (__builtin_clzl(l) != cz(l, lw) || __builtin_ctzl(l) != tz(l)) << 1;
    if (y) bad |= (__builtin_clzll(y) != cz(y, 64)) << 2;
    bad |= (__builtin_popcount(u) != pc(u) || __builtin_popcountl(l) != pc(l) || __builtin_popcountll(y) != pc(y)) << 3;
    bad |= (__builtin_ffs((int) u) != fs(u) || __builtin_ffsl((long) l) != fs(l)) << 4;
    bad |= (__builtin_parity(u) != (pc(u) & 1) || __builtin_parityl(l) != (pc(l) & 1) || __builtin_parityll(y) != (pc(y) & 1)) << 5;
    bad |= (__builtin_bswap16(h) != sw(h, 2) || __builtin_bswap32(w) != sw(w, 4)) << 6;
    bad |= (__builtin_bswap64(y) != sw(y, 8)) << 7;
  }
  return bad;
}

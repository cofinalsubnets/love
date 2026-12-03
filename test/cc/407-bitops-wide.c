/* long long's ctz and ffs at run time, held to plain loops over values no fold sees: a bit per
 * builtin that disagrees */
typedef unsigned long long u64;

static volatile u64 seed = 0x9e3779b97f4a7c15ULL;

static int tz(u64 x) { int n = 0; while (!(x >> n & 1)) n++; return n; }

int main(void) {
  int bad = 0;
  u64 x = seed;
  for (int i = 0; i < 48; i++) {
    x = x * 6364136223846793005ULL + 1442695040888963407ULL;
    u64 y = x << i % 64;
    if (i % 5 == 2) y &= 0xffffffff00000000ULL;
    if (i == 7) y = 1ULL << 63;
    if (y) bad |= (__builtin_ctzll(y) != tz(y)) << 0;
    bad |= (__builtin_ffsll((long long) y) != (y ? tz(y) + 1 : 0)) << 1;
  }
  volatile long long z = 0;
  bad |= (__builtin_ffsll(z) != 0) << 2;
  return bad;
}

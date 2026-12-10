/* a 32-bit / and % by a literal against the same by a divisor the compiler cannot see: odd and
 * even divisors, ones that fold the reciprocal's top bit back, the ends of each range, negative
 * dividends and the sign of their remainders, and the narrow types. the answer is the first
 * divisor that disagrees */
#define NI __attribute__((noinline))
#if __SIZEOF_INT__ >= 4
typedef int i32; typedef unsigned u32;
#else
typedef long i32; typedef unsigned long u32;
#endif
#define IMAX ((i32) 0x7fffffff)
#define IMIN (-IMAX - 1)
#define UMAX ((u32) 0xffffffffu)
#define S(k, n) \
  NI static i32 sq##k(i32 x) { return x / n; } \
  NI static i32 sr##k(i32 x) { return x % n; }
#define U(k, n) \
  NI static u32 uq##k(u32 x) { return x / n##u; } \
  NI static u32 ur##k(u32 x) { return x % n##u; }
#define B(k, n) S(k, n) U(k, n)
B(3, 3) B(5, 5) B(6, 6) B(7, 7) B(10, 10) B(12, 12) B(100, 100) B(641, 641) B(p, 1000000007) B(m, 0x7fffffff)
U(h, 0x80000001) U(f, 0xffffffff)
NI static int s1(i32 (*q)(i32), i32 (*r)(i32), i32 x, i32 n) { volatile i32 v = n; return q(x) != x / v || r(x) != x % v; }
NI static int u1(u32 (*q)(u32), u32 (*r)(u32), u32 x, u32 n) { volatile u32 v = n; return q(x) != x / v || r(x) != x % v; }
NI static int st(i32 (*q)(i32), i32 (*r)(i32), i32 n) {
  i32 p[13]; unsigned i; u32 c;
  p[0] = 0; p[1] = 1; p[2] = -1; p[3] = n - 1; p[4] = n; p[5] = (i32) ((u32) n + 1); p[6] = -n; p[7] = -n + 1;
  p[8] = -n - 1; p[9] = IMIN; p[10] = IMIN + 1; p[11] = IMAX; p[12] = IMAX - 1;
  for (i = 0; i < 13; i++) if (s1(q, r, p[i], n)) return 1;
  for (c = 0; c < 200; c++)
    if (s1(q, r, (i32) (0x7fffffffu - c * 21474827u), n) || s1(q, r, (i32) (c * 21474841u - 0x7fffffffu - 1), n)) return 1;
  return 0; }
NI static int ut(u32 (*q)(u32), u32 (*r)(u32), u32 n) {
  u32 p[10]; unsigned i; u32 c;
  p[0] = 0; p[1] = 1; p[2] = n - 1; p[3] = n; p[4] = n + 1; p[5] = 0x7fffffffu; p[6] = 0x80000000u; p[7] = 0x80000001u;
  p[8] = UMAX - 1; p[9] = UMAX;
  for (i = 0; i < 10; i++) if (u1(q, r, p[i], n)) return 1;
  for (c = 0; c < 200; c++) if (u1(q, r, UMAX - c * 21474827u, n)) return 1;
  return 0; }
#define T(k, n) (st(sq##k, sr##k, n) || ut(uq##k, ur##k, n##u))
NI static int hq(short x) { return x / 7; }
NI static int hr(short x) { return x % 7; }
NI static int cq(signed char x) { return x / 3; }
NI static unsigned br(unsigned char x) { return x % 10u; }
NI static unsigned wq(unsigned short x) { return x / 641u; }
int main(void) {
  volatile short s7 = 7; volatile signed char s3 = 3; long x; unsigned y;
  if (T(3, 3)) return 1;
  if (T(5, 5)) return 2;
  if (T(6, 6)) return 3;
  if (T(7, 7)) return 4;
  if (T(10, 10)) return 5;
  if (T(12, 12)) return 6;
  if (T(100, 100)) return 7;
  if (T(641, 641)) return 8;
  if (T(p, 1000000007)) return 9;
  if (T(m, 0x7fffffff)) return 10;
  if (ut(uqh, urh, 0x80000001u) || ut(uqf, urf, 0xffffffffu)) return 11;
  /* C truncates toward zero: a negative dividend's remainder is negative or zero */
  if (sr7(-1) != -1 || sr7(-8) != -1 || sq7(-8) != -1 || sr7(-7) != 0 || sq7(-6) != 0) return 12;
  if (sr10(-25) != -5 || sr6(-7) != -1 || sr12(-13) != -1 || sq12(-13) != -1 || sr3(IMIN) != -2) return 13;
  for (x = -32768; x < 32767; x += 97) if (hq((short) x) != (short) x / s7 || hr((short) x) != (short) x % s7) return 14;
  for (x = -128; x < 128; x++) if (cq((signed char) x) != (signed char) x / s3) return 15;
  for (y = 0; y < 256; y++) if (br((unsigned char) y) != y % 10 || wq((unsigned short) (y * 257)) != y * 257 / 641) return 16;
  return 0; }

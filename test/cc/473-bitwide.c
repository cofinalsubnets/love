/* C23's _BitInt from 65 to 128 bits: wrapping at its width, sign extension from bit n-1, clang's
 * size and alignment, arithmetic and conversions, and calls by value, on the stack, variadic and in
 * a struct. where mooncc's widest is 64 (i386, rv32, mips, t16) the answer stands without them */
#define NI __attribute__((noinline))
#include <stdarg.h>

#if defined(__BITINT_MAXWIDTH__) && __BITINT_MAXWIDTH__ >= 128 && !defined(__i386__) && !defined(__mips__) \
  && !(defined(__riscv) && __riscv_xlen == 32)
typedef _BitInt(100) s100;
typedef unsigned _BitInt(100) u100;
typedef unsigned _BitInt(65) u65;
typedef _BitInt(128) s128;
typedef unsigned _BitInt(127) u127;

struct hold { char c; s100 x; };
/* rv64's gcc aligns one to 16, its clang (and so mooncc) to 8 */
#if defined(__aarch64__) || defined(__riscv) && !defined(__clang__) && !defined(__mooncc__)
#define WAL 16
#else
#define WAL 8
#endif

NI s100 mul(s100 a, s100 b) { return a * b; }
NI s100 mix(int a, s100 b, u65 c, double d, s128 e) { return b + c + a + (s100)(long)d + e; }
NI u100 sum8(u100 a, u100 b, u100 c, u100 d, u100 e, u100 f, u100 g, u100 h) { return a + b + c + d + e + f + g + h; }
NI s100 vsum(int n, ...) {
  va_list ap; va_start(ap, n);
  s100 t = 0;
  for (int i = 0; i < n; i++) t += va_arg(ap, s100);
  va_end(ap);
  return t;
}
NI struct hold wrap(s100 x) { struct hold h = { 7, x }; return h; }
NI u65 up(u65 x) { return x + 1; }
/* arm's __int128 has no floating conversion yet, and a _BitInt past 64 bits is one */
NI int fconv(void) {
#ifdef __arm__
  return 2;
#else
  return ((double)((u100)1 << 99) == 0x1p99) + ((s100)-0x1p80 == -((s100)1 << 80));
#endif
}

static u100 gu = 0xfffffffffffffffffffffffffuwb;

int main(void) {
  int r = 0;
  u65 a = ~(u65)0; a += 1;                       r += a == 0;
  u65 b = 1; b <<= 64;                           r += b == 0x10000000000000000uwb;
  s100 m = (s100)1 << 98; m = m + m;             r += m < 0 && m == (s100)((u100)1 << 99);
  r += sizeof(s100) == 16 && _Alignof(s100) == WAL && _Alignof(u65) == WAL;
  r += sizeof(struct hold) == 16 + WAL;
  r += mul(12345678901234567wb, 1000000007wb) == 12345678987654319308641969wb;
  u100 q = 0xabcdef0123456789abcdef012uwb;      r += q / 7 == 0x188b2224bbe557ef188b2224buwb && q % 7 == 5;
  r += ((s100)-8 >> 1) == -4;
  r += fconv();                                  /* 2 */
  r += mix(-3, (s100)1 << 90, ~(u65)0, 2.0, -((s128)1 << 98)) == ((s100)1 << 90) + 0x1ffffffffffffffffwb - 1 - ((s128)1 << 98);
  r += sum8(1, 2, 3, 4, 5, 6, 7, (u100)1 << 99) == ((u100)1 << 99) + 28;
  r += vsum(3, (s100)-5, (s100)1 << 80, (s100)2) == ((s100)1 << 80) - 3;
  struct hold h = wrap(-((s100)1 << 95));        r += h.c == 7 && h.x == -((s100)1 << 95);
  gu += 1;                                       r += gu == 0;
  r += _Generic((s100)1 + 1LL, s100: 1, default: 0) && _Generic((u65)1 + (s100)1, s100: 1, default: 0);
  u127 z = 0; z--;                               r += z == ~(u127)0 && (z >> 126) == 1;
  s128 w = (s128)1 << 126; w *= 2;               r += w < 0;
  r += up(~(u65)0) == 0 && up(5) == 6;
  u65 k = ~(u65)0; k++;                          r += k == 0;
  return r;                                      /* 20 */
}
#else
int main(void) { return 20; }
#endif

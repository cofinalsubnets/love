/* _Float16: stored as binary16, its arithmetic a float's rounded once where it is stored, cast,
 * passed or returned; conversions round to nearest even straight from double and long double,
 * by value each way, named and variadic, alone and in structs */
#include <stdarg.h>

#define NI __attribute__((noinline))
typedef _Float16 h;
typedef union { h f; unsigned short u; } hu;

static unsigned bits(h x) { hu a; a.f = x; return a.u; }

struct h3 { h a, b, c; };
struct hf { h a; float b; };
struct hi { h a; int b; };

NI h add(h a, h b) { return a + b; }
NI h fma3(h a, h b, h c) { return a * b + c; }          /* one rounding, at the return */
NI h fma3r(h a, h b, h c) { h p = a * b; return p + c; } /* two */
NI h fromd(double d) { return d; }
NI h froml(long double d) { return d; }
NI h fromi(int i) { return i; }
NI int toi(h x) { return x; }
NI double tod(h x) { return x; }
NI struct h3 rot(struct h3 s) { struct h3 r = { s.b, s.c, s.a }; return r; }
NI struct hf hfx(struct hf s) { s.a = s.a * 2; s.b = s.b + s.a; return s; }
NI struct hi hix(struct hi s, h k) { s.a += k; s.b += 1; return s; }
NI int vsum(int n, ...)
{
  va_list ap;
  va_start(ap, n);
  float t = 0;
  for (int i = 0; i < n; i++) t += va_arg(ap, h);
  va_end(ap);
  return (int)(t * 4);
}

h gh = 1.5, garr[3] = { 0.25, -2, 65504 };

int main(void)
{
  volatile h one = 1, tiny = 0x1p-24;
  int a = 0;
  a += bits(add(gh, 2.25)) == 0x4380;                    /* 3.75 */
  /* (1 + 2^-10)^2 - 2^-11 - 2^-20: once, a tie up to 1 + 2^-9; twice, just under it, to 1 + 2^-10 */
  a += bits(fma3(1 + 0x1p-10, 1 + 0x1p-10, -0x1p-11 - 0x1p-20)) == 0x3c02;
  a += bits(fma3r(1 + 0x1p-10, 1 + 0x1p-10, -0x1p-11 - 0x1p-20)) == 0x3c01;
  a += bits(fromd(1 + 0x1p-11)) == 0x3c00;               /* a tie, to even */
  a += bits(fromd(1 + 0x1p-11 + 0x1p-40)) == 0x3c01;     /* past it: up, where a float between rounds down */
  a += bits(froml(1 + 0x1p-11 + 0x1p-40L)) == 0x3c01;
  a += bits(fromd(65519)) == 0x7bff && bits(fromd(65520)) == 0x7c00 && bits(fromd(-1e9)) == 0xfc00;
  a += bits(fromd(0x1p-25)) == 0 && bits(fromd(0x1.8p-25)) == 1 && bits(fromd(0x1p-24)) == 1;
  a += bits(fromd(-0.0)) == 0x8000 && bits(fromd(0x1.ffcp-15)) == 0x0400;   /* the least normal, carried */
  a += bits(fromi(2049)) == 0x6800 && bits(fromi(-7)) == 0xc700;
  a += toi(-3.75) == -3 && tod(tiny) == 0x1p-24 && tod(garr[2]) == 65504;
  a += sizeof(one + one) == 2 && _Generic(one * 2, h: 1, default: 0);
  h x = one;
  x += 0.5; x++; x *= garr[0];                            /* (1 + 0.5 + 1) / 4 */
  a += bits(x) == 0x3900;
  a += (x < one) + !!tiny + !(h)-0.0 + (one == 1) + (garr[1] < 0);
  struct h3 s = { 1, 2, 3 };
  s = rot(s);
  a += s.a == 2 && s.b == 3 && s.c == 1;
  struct hf f = { 0.75, 1 };
  f = hfx(f);
  a += f.a == 1.5 && f.b == 2.5f;
  struct hi k = { 3, 9 };
  k = hix(k, 0.5);
  a += k.a == 3.5 && k.b == 10;
  a += vsum(3, (h)1.25, garr[0], (h)-0.5) == 4;
  return a;                                               /* 13 + 5 + 4 */
}

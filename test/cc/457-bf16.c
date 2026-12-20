/* __bf16: stored as bfloat16, a single's top half, its arithmetic a float's rounded once where it
 * is stored, cast, passed or returned; conversions round to nearest even straight from double
 * and long double, an integer or a _Float16 through a float, by value each way, named and
 * variadic, alone and in structs */
#include <stdarg.h>

#define NI __attribute__((noinline))
typedef __bf16 b;
typedef union { b f; unsigned short u; } bu;

static unsigned bits(b x) { bu a; a.f = x; return a.u; }
static b frombits(unsigned u) { bu a; a.u = (unsigned short)u; return a.f; }

struct y3 { b a, b, c; };
struct yf { b a; float b; };
struct yh { b a; _Float16 b; };

NI b add(b x, b y) { return x + y; }
NI b fma3(b x, b y, b z) { return x * y + z; }          /* one rounding, at the return */
NI b fma3r(b x, b y, b z) { b p = x * y; return p + z; } /* two */
NI b fromf(float f) { return f; }
NI b fromd(double d) { return d; }
NI b froml(long double d) { return d; }
NI b fromi(int i) { return i; }
NI b fromh(_Float16 h) { return h; }
NI _Float16 toh(b x) { return x; }
NI int toi(b x) { return x; }
NI double tod(b x) { return x; }
NI struct y3 rot(struct y3 s) { struct y3 r = { s.b, s.c, s.a }; return r; }
NI struct yf yfx(struct yf s) { s.a = s.a * 2; s.b = s.b + s.a; return s; }
NI struct yh yhx(struct yh s, b k) { s.a += k; s.b += 1; return s; }
NI int vsum(int n, ...)
{
  va_list ap;
  va_start(ap, n);
  float t = 0;
  for (int i = 0; i < n; i++) t += va_arg(ap, b);
  va_end(ap);
  return (int)(t * 4);
}

b gy = 1.5, garr[3] = { 0.25, -2, 3.0e38 };

int main(void)
{
  volatile b one = 1, tiny = frombits(1);
  volatile float nf = __builtin_nanf(""), sub = 0x1p-130f;
  int a = 0;
  a += bits(add(gy, 2.25)) == 0x4070;                    /* 3.75 */
  /* (1 + 2^-7)^2 - 2^-8 - 2^-15: once, just past a tie up to 1 + 2^-6; twice, just under it, to 1 + 2^-7 */
  a += bits(fma3(1 + 0x1p-7, 1 + 0x1p-7, -0x1p-8 - 0x1p-15)) == 0x3f82;
  a += bits(fma3r(1 + 0x1p-7, 1 + 0x1p-7, -0x1p-8 - 0x1p-15)) == 0x3f81;
  a += bits(fromf(1 + 0x1p-8f)) == 0x3f80;               /* a tie, to even */
  a += bits(fromf(1 + 0x1p-8f + 0x1p-20f)) == 0x3f81;
  a += bits(fromd(1 + 0x1p-8 + 0x1p-40)) == 0x3f81;      /* past it: up, where a float between rounds down */
  a += bits(froml(1 + 0x1p-8 + 0x1p-40L)) == 0x3f81;
  a += bits(fromd(3.39e38)) == 0x7f7f && bits(fromd(3.4e38)) == 0x7f80 && bits(fromd(-1e300)) == 0xff80;
  a += bits(fromd(0x1p-134)) == 0 && bits(fromd(0x1.8p-134)) == 1 && bits(fromd(0x1p-133)) == 1;
  a += bits(fromf(sub)) == 8 && bits(fromf(-0.0f)) == 0x8000 && bits(fromf(nf)) == 0x7fc0;
  a += bits(fromi(257)) == 0x4380 && bits(fromi(-7)) == 0xc0e0;
  a += bits(fromh(1.5)) == 0x3fc0 && toh(1 + 0x1p-7) == 1 + 0x1p-7;
  a += toi(-3.75) == -3 && tod(tiny) == 0x1p-133 && bits(garr[2]) == 0x7f62;
  a += sizeof(one + one) == 2 && _Generic(one * 2, b: 1, default: 0);
  a += sizeof(one + (_Float16)1) == 2 && _Generic(one + (_Float16)1, _Float16: 1, default: 0)
       && sizeof(one + 1.0f) == 4;
  b x = one;
  x += 0.5; x++; x *= garr[0];                            /* (1 + 0.5 + 1) / 4 */
  a += bits(x) == 0x3f20;
  a += (x < one) + !!tiny + !(b)-0.0 + (one == 1) + (garr[1] < 0);
  struct y3 s = { 1, 2, 3 };
  s = rot(s);
  a += s.a == 2 && s.b == 3 && s.c == 1;
  struct yf f = { 0.75, 1 };
  f = yfx(f);
  a += f.a == 1.5 && f.b == 2.5f;
  struct yh k = { 3, 9 };
  k = yhx(k, 0.5);
  a += k.a == 3.5 && k.b == 10;
  a += vsum(3, (b)1.25, garr[0], (b)-0.5) == 4;
  return a;                                               /* 16 + 5 + 4 */
}

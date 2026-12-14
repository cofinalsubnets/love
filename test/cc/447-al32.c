/* aggregates aligned to 32 by value: on the stack past the registers, returned, an HFA, and variadic */
#include <stdarg.h>

#define NI __attribute__((noinline))
/* a struct's address off its 32: 0 where the caller laid it aligned. AAPCS32 caps an argument at 8,
   and gcc leaves the param where it came */
#ifdef __arm__
#define OFF(p) 0
#else
#define OFF(p) ((long long)((unsigned long)(p) & 31) * 100000)
#endif

struct a32 { long long a; int b; } __attribute__((aligned(32)));
struct d32 { double a, b, c, d; } __attribute__((aligned(32)));
struct m32 { int a __attribute__((aligned(32))); char c; };

/* -DPEER lays the callees alone and -DHOST the caller, for a pair across compilers */
#ifndef HOST
NI long long f1(int a, struct a32 x, int b) { return x.a * 3 + x.b + a * 5 + b * 7 + OFF(&x); }
NI long long f2(long long a, long long b, long long c, long long d, long long e, long long f, long long g,
                struct a32 x, long long y) { return a + b * 2 + c * 3 + d * 4 + e * 5 + f * 6 + g * 7 + x.a * 11 + x.b * 13 + y * 17 + OFF(&x); }
NI double f3(int a, struct d32 x, double y) { return x.a + x.b * 2 + x.c * 3 + x.d * 4 + y * 5 + a; }
NI long long f4(char a, struct m32 x, struct m32 y, short b) { return x.a * 3 + x.c + y.a * 5 + y.c * 7 + a + b * 11 + OFF(&x) + OFF(&y); }
NI struct a32 r1(long long a) { struct a32 r = { a * 2, 9 }; return r; }
NI struct d32 r2(double a) { struct d32 r = { a, a * 2, a * 3, a * 4 }; return r; }
NI long long v1(int n, ...)
{
  va_list ap; va_start(ap, n);
  long long h = n;
  for (int i = 0; i < n; i++) {
    struct a32 x = va_arg(ap, struct a32); h = h * 31 + x.a + x.b;
    int k = va_arg(ap, int); h = h * 31 + k;
    struct m32 m = va_arg(ap, struct m32); h = h * 31 + m.a + m.c;
  }
  va_end(ap);
  return h;
}
#else
long long f1(int, struct a32, int);
long long f2(long long, long long, long long, long long, long long, long long, long long, struct a32, long long);
double f3(int, struct d32, double); long long f4(char, struct m32, struct m32, short);
struct a32 r1(long long); struct d32 r2(double); long long v1(int, ...);
#endif

#ifndef PEER
long long (*volatile p1)(int, struct a32, int) = f1;

int main(void)
{
  struct a32 x = { 1000, 7 }, y = { 20, 3 }; struct d32 d = { 1.5, 2.5, 3.5, 4.5 };
  struct m32 m = { 6, 8 }, w = { 2, 4 };
  unsigned long long h = 0;
  h = h * 131 + (unsigned long long)p1(1, x, 2);
  h = h * 131 + (unsigned long long)f2(1, 2, 3, 4, 5, 6, 7, x, 8);
  h = h * 131 + (unsigned long long)(f3(1, d, 0.5) * 8);
  h = h * 131 + (unsigned long long)f4(1, m, w, 2);
  struct a32 a = r1(21); h = h * 131 + (unsigned long long)(a.a + a.b);
  struct d32 b = r2(3); h = h * 131 + (unsigned long long)(b.a + b.d);
  h = h * 131 + (unsigned long long)v1(3, x, 9, m, y, 10, w, x, 11, m);
  return (int)((unsigned)(h ^ h >> 32) % 251);
}
#endif

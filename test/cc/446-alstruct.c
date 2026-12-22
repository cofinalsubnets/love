/* aggregates aligned past 8, of long doubles, and empty, by value each way, named and variadic */
#include <stdarg.h>

#define NI __attribute__((noinline))
/* a struct's address off its 16: 0 where the callee holds it aligned. AAPCS32 caps an argument at 8,
   and gcc leaves the param where it came */
#ifdef __arm__
#define OFF(p) 0
#else
#define OFF(p) ((long long)((unsigned long)(p) & 15) * 100000)
#endif

struct al16 { long long a; int b; } __attribute__((aligned(16)));
struct al16m { long long a[3]; } __attribute__((aligned(16)));
struct i8 { int a, b; } __attribute__((aligned(8)));
struct ea { long double a; };
struct e2 { long double a, b; };
struct em { };

/* -DPEER lays the callees alone and -DHOST the caller, for a pair across compilers */
#ifndef HOST
NI long long f1(int a, struct al16 x, int b) { return x.a * 3 + x.b + a * 5 + b * 7 + OFF(&x); }
NI long long f2(int a, int c, int d, struct al16 x, int b) { return x.a + x.b * 3 + a + c * 5 + d * 7 + b * 11 + OFF(&x); }
NI long long f3(char a, struct al16m x, short b, struct i8 y, int c) { return x.a[0] + x.a[2] * 3 + a + b * 5 + y.a * 7 + y.b * 11 + c * 13; }
NI long double f4(int a, struct ea x, struct e2 y, long b) { return x.a * 3 + y.a * 5 + y.b * 7 + a + b * 11; }
NI long long f6(int a, struct i8 x, int b) { return x.a * 3 + x.b * 5 + a * 7 + b * 11; }
NI int f5(int a, struct em e, int b, struct em f, int c) { (void)e; (void)f; return a + b * 3 + c * 5; }
NI struct al16 r1(long long a) { struct al16 r = { a * 2, 9 }; return r; }
NI struct e2 r2(long double a) { struct e2 r = { a, a * 2 }; return r; }
NI struct em r3(int *p) { struct em r; *p += 1; return r; }
NI long long v1(int n, ...)
{
  va_list ap; va_start(ap, n);
  long long h = n;
  struct al16 x = va_arg(ap, struct al16); h = h * 31 + x.a + x.b;
  int k = va_arg(ap, int); h = h * 31 + k;
  struct ea y = va_arg(ap, struct ea); h = h * 31 + (long long)(y.a * 4);
  struct al16m z = va_arg(ap, struct al16m); h = h * 31 + z.a[1];
  struct e2 w = va_arg(ap, struct e2); h = h * 31 + (long long)(w.b * 4);
  struct i8 u = va_arg(ap, struct i8); h = h * 31 + u.b;
  va_end(ap);
  return h;
}

#else
long long f1(int, struct al16, int); long long f2(int, int, int, struct al16, int);
long long f3(char, struct al16m, short, struct i8, int); long double f4(int, struct ea, struct e2, long);
long long f6(int, struct i8, int); int f5(int, struct em, int, struct em, int);
struct al16 r1(long long); struct e2 r2(long double); struct em r3(int *); long long v1(int, ...);
#endif

#ifndef PEER
long long (*volatile p1)(int, struct al16, int) = f1;

int main(void)
{
  struct al16 x = { 1000, 7 }; struct al16m m = { { 3, 4, 5 } }; struct i8 y = { 6, 8 };
  struct ea e = { 2.5L }; struct e2 d = { 1.25L, 0.5L }; struct em z;
  unsigned long long h = 0;
  int n = 0;
  h = h * 131 + (unsigned long long)p1(1, x, 2);
  h = h * 131 + (unsigned long long)f2(1, 2, 3, x, 4);
  h = h * 131 + (unsigned long long)f3(1, m, 2, y, 3);
  h = h * 131 + (unsigned long long)(f4(1, e, d, 2) * 8);
  h = h * 131 + (unsigned long long)f5(1, z, 2, z, 3);
  h = h * 131 + (unsigned long long)f6(1, y, 2);
  struct al16 a = r1(21); h = h * 131 + (unsigned long long)(a.a + a.b);
  struct e2 b = r2(3); h = h * 131 + (unsigned long long)(b.a + b.b);
  r3(&n); r3(&n); h = h * 131 + (unsigned long long)n;
  h = h * 131 + (unsigned long long)v1(5, x, 9, e, m, d, y);
  return (int)((unsigned)(h ^ h >> 32) % 251);
}
#endif

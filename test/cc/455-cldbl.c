/* long double _Complex: + - * / and unary -, by value each way, named and variadic, mixed with
 * double complex and reals, a long double's precision kept in each part. answers stay exact */
#include <complex.h>
#include <stdarg.h>

#define NI __attribute__((noinline))
typedef long double _Complex lc;
typedef union { lc z; long double p[2]; } lu;

static lc mk(long double re, long double im) { lu u; u.p[0] = re; u.p[1] = im; return u.z; }
static long double re(lc z) { lu u; u.z = z; return u.p[0]; }
static long double im(lc z) { lu u; u.z = z; return u.p[1]; }
static double dpart(double _Complex z, int k) { union { double _Complex z; double p[2]; } u; u.z = z; return u.p[k]; }

/* CMPLXL, a constant, its parts long double's own */
static lc sc = CMPLXL(1.0L + 0x1p-60L, -2.0L);
NI lc mkl(long double x, long double y) { return CMPLXL(x, y); }

struct holds { char c; lc z; int k; };

NI lc add(lc a, lc b) { return a + b; }
NI lc mul(lc a, lc b) { return a * b; }
NI lc dvc(lc a, lc b) { return a / b; }
NI lc dvr(lc a, long double r) { return a / r; }
NI lc neg(lc a) { return -a; }
NI lc widen(double _Complex d) { return d; }
NI double _Complex narrow(lc z) { return z; }
NI long double real(lc z) { return z; }
NI lc fromreal(long double r) { return r; }
NI lc mix(double _Complex d, lc z) { return d * z + 2.0L; }
NI lc hold(struct holds h) { return h.z * h.k + h.c; }
NI lc va(int n, ...)
{
  va_list ap;
  va_start(ap, n);
  lc s = 0;
  while (n--) s += va_arg(ap, lc);
  va_end(ap);
  return s;
}

int main(void)
{
  lc a = mk(1.25L, 3.0L), b = mk(0.5L, -2.0L);
  lc s = add(a, b);                               /* 1.75 + 1i */
  lc p = mul(a, b);                               /* 6.625 - 1i */
  lc q = dvc(mk(4, 2), mk(1, 1));                 /* 3 - 1i */
  lc r = dvr(mk(9, -6), 3.0L);                    /* 3 - 2i */
  lc n = neg(a);                                  /* -1.25 - 3i */
  lc w = widen(1.5 + 2.0i);                       /* 1.5 + 2i */
  double _Complex d = narrow(mk(2.5L, -0.5L));    /* 2.5 - 0.5i */
  lc m = mix(1.0 + 1.0i, mk(2, 3));               /* 1 + 5i */
  struct holds h = { 3, mk(1, 2), 4 };
  lc hz = hold(h);                                /* 7 + 8i */
  lc v = va(3, mk(1, 1), mk(2, 3), mk(-4, 0.5L)); /* -1 + 4.5i */
  lc c = a;
  c *= 2;                                         /* 2.5 + 6i */
  c -= mk(0.5L, 1);                               /* 2 + 5i */
  /* a part past a double's 53 bits: 1 + 2^-60 survives where long double is wider */
  long double tiny = 1.0L / (1LL << 60);
  lc t = add(mk(1, 0), mk(tiny, 0)) - 1.0L;
  int wide = sizeof(long double) > sizeof(double);
  int kept = re(t) * (1LL << 60) == 1.0L;
  int kc = (re(sc) - 1) * (1LL << 60) == 1.0L && im(sc) == -2
           && (re(mkl(1.0L + tiny, 0)) - 1) * (1LL << 60) == 1.0L;
  int h1 = (int)(re(s) * 4) + (int)im(s)                 /* 7 + 1 */
         + (int)(re(p) * 8) + (int)im(p)                 /* 53 - 1 */
         + (int)re(q) * 10 + (int)im(q)                  /* 30 - 1 */
         + (int)re(r) * 10 + (int)im(r)                  /* 30 - 2 */
         + (int)(re(n) * 4) + (int)im(n);                /* -5 - 3 */
  int h2 = (int)(re(w) * 2) + (int)im(w)                 /* 3 + 2 */
         + (int)(dpart(d, 0) * 2) + (int)(dpart(d, 1) * 2)   /* 5 - 1 */
         + (int)re(m) + (int)im(m)                       /* 1 + 5 */
         + (int)re(hz) + (int)im(hz)                     /* 7 + 8 */
         + (int)re(v) + (int)(im(v) * 2)                 /* -1 + 9 */
         + (int)re(c) + (int)im(c)                       /* 2 + 5 */
         + (int)(real(a) * 4) + (int)re(fromreal(6.0L)) + (int)im(fromreal(6.0L)); /* 5 + 6 + 0 */
  int h3 = (kept == wide) * 3 + (int)(sizeof(lc) == 2 * sizeof(long double))        /* 3 + 1 */
         + (kc == wide) + _Generic(__builtin_complex(1.0L, 2.0L), lc: 1, default: 0);  /* 1 + 1 */
  return h1 + h2 + h3;                                   /* 109 + 56 + 6 */
}

/* src/apps/moon/lib/moonlibc/math/cplx.c -- complex.h's double family, Annex G's special values
 * kept. the parts are worked as reals: _Complex's own * and / would turn an infinity into nans.
 * the inverses are Hull, Fairgrieve and Tang's; the float family rounds the double's answer */
#include <math.h>
#include <complex.h>

typedef union { double _Complex z; double p[2]; } cu;
static double _Complex mk(double x, double y) { cu u; u.p[0] = x; u.p[1] = y; return u.z; }
static double re(double _Complex z) { cu u; u.z = z; return u.p[0]; }
static double im(double _Complex z) { cu u; u.z = z; return u.p[1]; }
static int infp(double x) { return x - x != x - x && x == x; }   /* inf, not nan */
#define LN2 0.69314718055994530942
#define PI 3.14159265358979323846
#define PIO2 1.57079632679489661923
#define PIO4 0.78539816339744830962

double creal(double _Complex z) { return re(z); }
double cimag(double _Complex z) { return im(z); }
double cabs(double _Complex z) { return hypot(re(z), im(z)); }
double carg(double _Complex z) { return atan2(im(z), re(z)); }
double _Complex conj(double _Complex z) { return mk(re(z), -im(z)); }
double _Complex cproj(double _Complex z) {
  double x = re(z), y = im(z);
  return infp(x) || infp(y) ? mk(INFINITY, copysign(0.0, y)) : z; }

/* e**x times (cos y, sin y): exp(x/2) twice just past exp's overflow */
static double _Complex scis(double x, double y) {
  double c = cos(y), s = sin(y);
  if (x > 709.0 && x < 1454.0) { double e = exp(0.5 * x); return mk(c * e * e, s * e * e); }
  double e = exp(x);
  return mk(e * c, e * s); }
double _Complex cexp(double _Complex z) {
  double x = re(z), y = im(z);
  if (y == 0) return mk(exp(x), y);
  if (infp(x)) {
    if (y - y != y - y) return x > 0 ? mk(x, y - y) : mk(0.0, 0.0);   /* y inf or nan */
    return x > 0 ? mk(x * cos(y), x * sin(y)) : mk(0.0 * cos(y), 0.0 * sin(y)); }
  if (x != x || y - y != y - y) return mk(x + y - y, x + y - y);
  return scis(x, y); }

/* log|z| by log1p where |z| is near 1, the square's error carried by Dekker's split */
static void sq2(double a, double *h, double *l) {
  double c = a * 134217729.0, ah = c - (c - a), al = a - ah;
  *h = a * a; *l = ((ah * ah - *h) + 2 * ah * al) + al * al; }
static double logabs(double x, double y) {
  double ax = fabs(x), ay = fabs(y);
  if (ax < ay) { double t = ax; ax = ay; ay = t; }
  if (ax >= 0.5 && ax <= 1.5 && ay < 1 && ax * ax + ay * ay >= 0.5 && ax * ax + ay * ay <= 2) {
    /* hx + hy exactly as s + e, then s - 1 exact: s is within a factor 2 of 1 */
    double hx, lx, hy, ly; sq2(ax, &hx, &lx); sq2(ay, &hy, &ly);
    double s = hx + hy, b = s - hx, e = (hx - (s - b)) + (hy - b);
    return 0.5 * log1p((s - 1) + ((e + lx) + ly)); }
  if (ax > 0x1p1000) return log(hypot(0.5 * x, 0.5 * y)) + LN2;
  if (ax < 0x1p-1000) return log(hypot(0x1p60 * x, 0x1p60 * y)) - 60 * LN2;
  return log(hypot(x, y)); }
double _Complex clog(double _Complex z) {
  double x = re(z), y = im(z);
  return mk(logabs(x, y), atan2(y, x)); }

/* Kahan: the root of the larger leg first, the other part by division; scaled at the edges */
double _Complex csqrt(double _Complex z) {
  double x = re(z), y = im(z);
  if (infp(y)) return mk(INFINITY, y);
  if (x != x) return mk(x, x + y);
  if (infp(x)) {
    if (x > 0) return mk(x, y != y ? y : copysign(0.0, y));
    return mk(y != y ? y : 0.0, copysign(INFINITY, y)); }
  if (y != y) return mk(y, y);
  if (x == 0 && y == 0) return mk(0.0, y);
  double k = 1, ax = fabs(x), ay = fabs(y);
  if (ax > 0x1p1020 || ay > 0x1p1020) x *= 0.25, y *= 0.25, k = 2;
  else if (ax < 0x1p-1020 && ay < 0x1p-1020) x *= 0x1p108, y *= 0x1p108, k = 0x1p-54;
  double t = sqrt(0.5 * (fabs(x) + hypot(x, y)));
  if (x >= 0) return mk(k * t, k * (y / (2 * t)));
  return mk(k * (fabs(y) / (2 * t)), k * copysign(t, y)); }

double _Complex cpow(double _Complex z, double _Complex w) {
  double a = re(w), b = im(w);
  if (a == 0 && b == 0) return mk(1.0, 0.0);
  double x = re(z), y = im(z);
  if (x == 0 && y == 0 && b == 0 && a > 0) return mk(0.0, 0.0);
  double lr = logabs(x, y), li = atan2(y, x);
  return cexp(mk(lr * a - li * b, lr * b + li * a)); }

/* the hyperbolics: Annex G's table for an infinite or nan part, else the parts by sinh, cosh */
/* e**a/2 times c, past exp's overflow where c is small enough */
static double hscale(double a, double c) {
  if (a < 709.0) return 0.5 * exp(a) * c;
  if (a < 1454.0) { double e = exp(0.5 * a); return 0.5 * e * c * e; }
  return c * INFINITY; }
double _Complex csinh(double _Complex z) {
  double x = re(z), y = im(z);
  if (x - x == x - x && y - y == y - y) {   /* both finite */
    if (y == 0) return mk(sinh(x), y);
    if (fabs(x) < 22) return mk(sinh(x) * cos(y), cosh(x) * sin(y));
    double a = fabs(x);
    return mk((x < 0 ? -1 : 1) * hscale(a, cos(y)), hscale(a, sin(y))); }
  if (x == 0) return mk(x, y - y);                                  /* +-0 + i inf or nan */
  if (y == 0) return mk(x, y);                                      /* inf or nan + i0 */
  if (infp(x)) {
    if (y - y != y - y) return mk(x, y - y);                        /* inf + i inf or nan */
    return mk(x * cos(y), INFINITY * sin(y)); }
  return mk((x + y) - (x + y) + x * y, (x + y) - (x + y) + x * y);   /* nans */ }
double _Complex ccosh(double _Complex z) {
  double x = re(z), y = im(z);
  if (x - x == x - x && y - y == y - y) {
    if (y == 0) return mk(cosh(x), x * y);
    if (fabs(x) < 22) return mk(cosh(x) * cos(y), sinh(x) * sin(y));
    double a = fabs(x);
    return mk(hscale(a, cos(y)), copysign(1.0, x) * hscale(a, sin(y))); }
  if (x == 0) return mk(y - y, x * copysign(0.0, y - y));            /* nan +- i0 */
  if (y == 0) return mk(x * x, copysign(0.0, x) * y);                /* inf or nan + i0 */
  if (infp(x)) {
    if (y - y != y - y) return mk(x * x, x * (y - y));
    return mk(INFINITY * cos(y), x * sin(y)); }
  return mk((x * x) * (y - y), (x + x) * (y - y)); }
double _Complex ctanh(double _Complex z) {
  double x = re(z), y = im(z);
  if (x != x) return mk(x, y == 0 ? y : x);
  if (infp(x)) {
    if (y - y != y - y) return mk(copysign(1.0, x), copysign(0.0, y));
    return mk(copysign(1.0, x), copysign(0.0, sin(2 * y))); }
  if (y - y != y - y) return mk(x == 0 ? x : y - y, y - y);
  double sy = sin(y), cy = cos(y);
  if (fabs(x) >= 22) return mk(copysign(1.0, x), 4 * sy * cy * exp(-2 * fabs(x)));
  /* sinh^2 + cos^2: two squares, so nothing cancels */
  double sh = sinh(x), ch = cosh(x), d = sh * sh + cy * cy;
  return mk(sh * ch / d, sy * cy / d); }
double _Complex csin(double _Complex z) { double _Complex w = csinh(mk(-im(z), re(z))); return mk(im(w), -re(w)); }
double _Complex ccos(double _Complex z) { return ccosh(mk(-im(z), re(z))); }
double _Complex ctan(double _Complex z) { double _Complex w = ctanh(mk(-im(z), re(z))); return mk(im(w), -re(w)); }

/* asin's and acos's real parts and the magnitude of their imaginary one, for x, y >= 0 */
static void arcs(double x, double y, double *as, double *ac, double *m) {
  if (x != x || y != y) {
    if (infp(x) || infp(y)) { *as = *ac = x + y; *m = INFINITY; return; }
    if (x == 0) { *as = x; *ac = PIO2; *m = y; return; }
    *as = *ac = *m = x + y; return; }
  if (infp(x) || infp(y)) {
    *m = INFINITY;
    if (infp(x) && infp(y)) *as = *ac = PIO4;
    else if (infp(x)) *as = PIO2, *ac = 0;
    else *as = 0, *ac = PIO2;
    return; }
  if (x > 0x1p500 || y > 0x1p500) {                     /* -i log 2iz */
    *m = log(hypot(0.5 * x, 0.5 * y)) + 2 * LN2; *as = atan2(x, y); *ac = atan2(y, x); return; }
  if (x < 0x1p-27 && y < 0x1p-27) { *as = x; *ac = PIO2 - x; *m = y; return; }
  double R = hypot(x + 1, y), S = hypot(x - 1, y), A = 0.5 * (R + S), B = x / A;
  /* y*y over each sum, as y times y over it, so a tiny y does not underflow first */
  double yr = y * (y / (R + x + 1)), ys = x < 1 ? y * (y / (S + (1 - x))) : 0;
  if (B <= 0.6417) *as = asin(B), *ac = acos(B);
  else if (x <= 1) {
    double d = sqrt(0.5 * (A + x) * (yr + (S + (1 - x))));
    *as = atan(x / d); *ac = atan(d / x); }
  else {
    double d = y * sqrt(0.5 * ((A + x) / (R + x + 1) + (A + x) / (S + (x - 1))));
    *as = atan(x / d); *ac = atan(d / x); }
  if (x < 1 && y < 0x1p-60 * (1 - x)) *m = y / sqrt((1 - x) * (1 + x));   /* am1 would underflow */
  else if (A <= 1.5) {
    double am1 = x < 1 ? 0.5 * (yr + ys) : 0.5 * (yr + (S + (x - 1)));
    *m = log1p(am1 + sqrt(am1 * (A + 1))); }
  else *m = log(A + sqrt((A - 1) * (A + 1))); }
double _Complex casin(double _Complex z) {
  double x = re(z), y = im(z), as, ac, m;
  arcs(fabs(x), fabs(y), &as, &ac, &m);
  return mk(copysign(as, x), copysign(m, y)); }
double _Complex cacos(double _Complex z) {
  double x = re(z), y = im(z), as, ac, m;
  arcs(fabs(x), fabs(y), &as, &ac, &m);
  return mk(x < 0 ? PI - ac : ac, copysign(m, -y)); }
double _Complex casinh(double _Complex z) { double _Complex w = casin(mk(-im(z), re(z))); return mk(im(w), -re(w)); }
double _Complex cacosh(double _Complex z) {
  double _Complex w = cacos(z);
  double a = re(w), b = im(w);
  if (a != a) return mk(fabs(b), a);
  if (b != b) return mk(b, a);
  return mk(fabs(b), copysign(a, im(z))); }

/* atanh for x, y >= 0: Kahan's halves, the real by log1p, or by logs where the quotient is huge */
double _Complex catanh(double _Complex z) {
  double x = re(z), y = im(z), ax = fabs(x), ay = fabs(y), r, i;
  if (ax != ax || ay != ay) {
    if (infp(ay)) r = copysign(0.0, x), i = copysign(PIO2, y);
    else if (infp(ax) || ax == 0) r = copysign(0.0, x), i = y + y;
    else r = i = x + y;
    return mk(r, i); }
  if (infp(ax) || infp(ay)) return mk(copysign(0.0, x), copysign(PIO2, y));
  if (ax > 0x1p500 || ay > 0x1p500) { double h = hypot(0.5 * ax, 0.5 * ay); r = 0.5 * ax / h * (0.5 / h); i = PIO2; }
  else if (ax < 0x1p-27 && ay < 0x1p-27) r = ax, i = ay;
  else {
    double d = (1 - ax) * (1 - ax) + ay * ay;
    if (d < 0x1p-200 * ax) r = 0.25 * log(4 * ax) - 0.5 * log(hypot(1 - ax, ay));
    else r = 0.25 * log1p(4 * ax / d);
    i = 0.5 * atan2(2 * ay, (1 - ax) * (1 + ax) - ay * ay); }
  return mk(copysign(r, x), copysign(i, y)); }
double _Complex catan(double _Complex z) { double _Complex w = catanh(mk(-im(z), re(z))); return mk(im(w), -re(w)); }

/* the float family: the double's answer, rounded once */
typedef union { float _Complex z; float p[2]; } cf;
static float _Complex mkf(double _Complex w) { cf u; u.p[0] = (float) re(w); u.p[1] = (float) im(w); return u.z; }
static double _Complex up(float _Complex z) { cf u; u.z = z; return mk(u.p[0], u.p[1]); }
float crealf(float _Complex z) { cf u; u.z = z; return u.p[0]; }
float cimagf(float _Complex z) { cf u; u.z = z; return u.p[1]; }
float cabsf(float _Complex z) { return (float) cabs(up(z)); }
float cargf(float _Complex z) { return (float) carg(up(z)); }
float _Complex conjf(float _Complex z) { cf u; u.z = z; u.p[1] = -u.p[1]; return u.z; }
float _Complex cprojf(float _Complex z) { return mkf(cproj(up(z))); }
#define F1(g) float _Complex g##f(float _Complex z) { return mkf(g(up(z))); }
F1(cexp) F1(clog) F1(csqrt) F1(csin) F1(ccos) F1(ctan) F1(casin) F1(cacos) F1(catan)
F1(csinh) F1(ccosh) F1(ctanh) F1(casinh) F1(cacosh) F1(catanh)
float _Complex cpowf(float _Complex z, float _Complex w) { return mkf(cpow(up(z), up(w))); }

/* the long double family where long double is double: the double's, exactly */
#if __LDBL_MANT_DIG__ == __DBL_MANT_DIG__
typedef union { long double _Complex z; long double p[2]; } cl;
static long double _Complex mkl(double _Complex w) { cl u; u.p[0] = re(w); u.p[1] = im(w); return u.z; }
static double _Complex dn(long double _Complex z) { cl u; u.z = z; return mk((double) u.p[0], (double) u.p[1]); }
long double creall(long double _Complex z) { return re(dn(z)); }
long double cimagl(long double _Complex z) { return im(dn(z)); }
long double cabsl(long double _Complex z) { return cabs(dn(z)); }
long double cargl(long double _Complex z) { return carg(dn(z)); }
#define L1(g) long double _Complex g##l(long double _Complex z) { return mkl(g(dn(z))); }
L1(conj) L1(cproj) L1(cexp) L1(clog) L1(csqrt) L1(csin) L1(ccos) L1(ctan) L1(casin) L1(cacos)
L1(catan) L1(csinh) L1(ccosh) L1(ctanh) L1(casinh) L1(cacosh) L1(catanh)
long double _Complex cpowl(long double _Complex z, long double _Complex w) { return mkl(cpow(dn(z), dn(w))); }
#endif

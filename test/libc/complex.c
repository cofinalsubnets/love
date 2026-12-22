/* <complex.h> against glibc's: each function over a grid of parts, tiny to huge and about the
 * branch points, to twelve digits; Annex G's special values exactly, where it fixes a sign;
 * the float family to five digits. a nan prints without its sign, which the isa picks */
#include <complex.h>
#include <math.h>
#include <stdio.h>
#include "say.h"

static char b[96];
static void part(char *o, double v, int dig) {
  if (v != v) sprintf(o, "nan");
  else if (v == 0) sprintf(o, signbit(v) ? "-0" : "0");
  else sprintf(o, "%.*g", dig, v); }
static void C(char const *nm, double _Complex z) {
  char r[40], i[40];
  part(r, creal(z), 12); part(i, cimag(z), 12);
  snprintf(b, sizeof b, "%s %s", r, i); say_s(nm, b); }
static void F(char const *nm, float _Complex z) {
  char r[40], i[40];
  part(r, crealf(z), 5); part(i, cimagf(z), 5);
  snprintf(b, sizeof b, "%s %s", r, i); say_s(nm, b); }

typedef double _Complex (*cf)(double _Complex);
static struct { char const *nm; cf f; } const fs[] = {
  { "cexp", cexp }, { "clog", clog }, { "csqrt", csqrt }, { "csin", csin }, { "ccos", ccos },
  { "ctan", ctan }, { "casin", casin }, { "cacos", cacos }, { "catan", catan }, { "csinh", csinh },
  { "ccosh", ccosh }, { "ctanh", ctanh }, { "casinh", casinh }, { "cacosh", cacosh }, { "catanh", catanh } };
static double const vs[] = { 0.0, -0.0, 1e-300, -2e-200, 3e-9, 0.25, -0.5, 0.7, 0.999, 1.0, -1.0,
                             1.0001, 2.0, -3.0, 10.0, -23.0, 50.0, 1e10, -1e200, 1e300 };
#define NV (sizeof vs / sizeof *vs)

int main(void) {
  double inf = 1.0 / 0.0, nn = 0.0 / 0.0;
  /* the parts, the builders and I */
  double _Complex z = 1.5 - 2.0 * I;
  C("1.5 - 2i", z); C("conj", conj(z)); C("I * I", I * I); C("CMPLX inf nan", CMPLX(inf, nn));
  C("CMPLX -0 inf", CMPLX(-0.0, inf)); F("CMPLXF", CMPLXF(0.5f, -4.0f));
  snprintf(b, sizeof b, "%.12g %.12g %.12g %.12g", creal(z), cimag(z), cabs(z), carg(z)); say_s("re im abs arg", b);
  snprintf(b, sizeof b, "%.12g %.12g", cabs(CMPLX(3e300, 4e300)), carg(CMPLX(-1.0, -0.0))); say_s("abs big, arg -1-0i", b);
  C("cproj finite", cproj(z)); C("cproj inf", cproj(CMPLX(nn, -inf))); C("cproj -inf", cproj(CMPLX(-inf, 2.0)));
  /* each function over the grid */
  for (unsigned k = 0; k < sizeof fs / sizeof *fs; k++)
    for (unsigned i = 0; i < NV; i++)
      for (unsigned j = 0; j < NV; j += 3) C(fs[k].nm, fs[k].f(CMPLX(vs[i], vs[(i + j) % NV])));
  /* cpow over finite pairs */
  C("cpow", cpow(CMPLX(2.0, 0.0), CMPLX(10.0, 0.0))); C("cpow i^i", cpow(I, I));
  C("cpow", cpow(CMPLX(-8.0, 0.0), CMPLX(1.0 / 3, 0.0))); C("cpow", cpow(CMPLX(1.5, -0.5), CMPLX(2.25, 1.0)));
  /* Annex G's special values whose signs it fixes */
  C("cexp +inf+i0", cexp(CMPLX(inf, 0.0))); C("cexp -inf+iy", cexp(CMPLX(-inf, 2.0)));
  C("cexp +inf+iy", cexp(CMPLX(inf, -3.0))); C("cexp nan+i0", cexp(CMPLX(nn, -0.0)));
  C("cexp x+iinf", cexp(CMPLX(1.0, inf))); C("cexp nan+iy", cexp(CMPLX(nn, 1.0)));
  C("clog -0+i0", clog(CMPLX(-0.0, 0.0))); C("clog +0-i0", clog(CMPLX(0.0, -0.0)));
  C("clog -inf+iy", clog(CMPLX(-inf, 1.0))); C("clog +inf+iy", clog(CMPLX(inf, -1.0)));
  C("clog -inf+iinf", clog(CMPLX(-inf, inf))); C("clog x+inan", clog(CMPLX(1.0, nn)));
  C("clog inf+inan", clog(CMPLX(-inf, nn))); C("clog nan+iinf", clog(CMPLX(nn, -inf)));
  C("csqrt +-0+i0", csqrt(CMPLX(-0.0, 0.0))); C("csqrt x+iinf", csqrt(CMPLX(-4.0, -inf)));
  C("csqrt nan+iinf", csqrt(CMPLX(nn, inf))); C("csqrt -inf+iy", csqrt(CMPLX(-inf, 2.0)));
  C("csqrt +inf+iy", csqrt(CMPLX(inf, -2.0))); C("csqrt +inf+inan", csqrt(CMPLX(inf, nn)));
  C("csqrt x+inan", csqrt(CMPLX(1.0, nn))); C("csqrt -4", csqrt(CMPLX(-4.0, -0.0)));
  C("csinh +0+i0", csinh(CMPLX(0.0, -0.0))); C("csinh +inf+i0", csinh(CMPLX(inf, 0.0)));
  C("csinh +inf+iy", csinh(CMPLX(inf, 2.0))); C("csinh -inf+iy", csinh(CMPLX(-inf, -1.0)));
  C("csinh nan+i0", csinh(CMPLX(nn, 0.0))); C("csinh x+iinf", csinh(CMPLX(1.0, inf)));
  C("ccosh +0+i0", ccosh(CMPLX(0.0, 0.0))); C("ccosh +inf+i0", ccosh(CMPLX(inf, 0.0)));
  C("ccosh +inf+iy", ccosh(CMPLX(inf, 2.0))); C("ccosh -inf+iy", ccosh(CMPLX(-inf, 1.0)));
  C("ccosh x+iinf", ccosh(CMPLX(1.0, inf))); C("ccosh nan+iy", ccosh(CMPLX(nn, 2.0)));
  C("ctanh +0+i0", ctanh(CMPLX(0.0, -0.0))); C("ctanh +inf+iy", ctanh(CMPLX(inf, 2.0)));
  C("ctanh -inf+iy", ctanh(CMPLX(-inf, -1.0))); C("ctanh nan+i0", ctanh(CMPLX(nn, -0.0)));
  C("ctanh x+inan", ctanh(CMPLX(1.0, nn))); C("ctanh 800+i1", ctanh(CMPLX(800.0, 1.0)));
  C("cacos +0+i0", cacos(CMPLX(0.0, 0.0))); C("cacos -0+inan", cacos(CMPLX(-0.0, nn)));
  C("cacos x+iinf", cacos(CMPLX(2.0, inf))); C("cacos -inf+iy", cacos(CMPLX(-inf, 1.0)));
  C("cacos +inf+iy", cacos(CMPLX(inf, -1.0))); C("cacos -inf+iinf", cacos(CMPLX(-inf, inf)));
  C("cacos +inf+iinf", cacos(CMPLX(inf, inf))); C("cacos nan+iinf", cacos(CMPLX(nn, inf)));
  C("casinh +0+i0", casinh(CMPLX(0.0, 0.0))); C("casinh x+iinf", casinh(CMPLX(1.0, inf)));
  C("casinh +inf+iy", casinh(CMPLX(inf, 1.0))); C("casinh +inf+iinf", casinh(CMPLX(inf, inf)));
  C("casinh +inf+inan", casinh(CMPLX(inf, nn))); C("casinh nan+i0", casinh(CMPLX(nn, 0.0)));
  C("cacosh +-0+i0", cacosh(CMPLX(-0.0, 0.0))); C("cacosh x+iinf", cacosh(CMPLX(1.0, inf)));
  C("cacosh -inf+iy", cacosh(CMPLX(-inf, 1.0))); C("cacosh +inf+iy", cacosh(CMPLX(inf, 1.0)));
  C("cacosh -inf+iinf", cacosh(CMPLX(-inf, inf))); C("cacosh +inf+inan", cacosh(CMPLX(inf, nn)));
  C("cacosh nan+iinf", cacosh(CMPLX(nn, inf))); C("cacosh -2", cacosh(CMPLX(-2.0, -0.0)));
  C("catanh +0+i0", catanh(CMPLX(0.0, 0.0))); C("catanh +0+inan", catanh(CMPLX(0.0, nn)));
  C("catanh +1+i0", catanh(CMPLX(1.0, 0.0))); C("catanh x+iinf", catanh(CMPLX(1.0, inf)));
  C("catanh +inf+iy", catanh(CMPLX(inf, 1.0))); C("catanh +inf+iinf", catanh(CMPLX(inf, inf)));
  C("catanh +inf+inan", catanh(CMPLX(inf, nn)));
  C("catanh 2+i0", catanh(CMPLX(2.0, 0.0))); C("catanh 2-i0", catanh(CMPLX(2.0, -0.0)));
  /* the float family */
  float _Complex w = 0.75f + 1.25f * I;
  F("cexpf", cexpf(w)); F("clogf", clogf(w)); F("csqrtf", csqrtf(w)); F("cpowf", cpowf(w, w));
  F("csinf", csinf(w)); F("ccosf", ccosf(w)); F("ctanf", ctanf(w)); F("casinf", casinf(w));
  F("cacosf", cacosf(w)); F("catanf", catanf(w)); F("csinhf", csinhf(w)); F("ccoshf", ccoshf(w));
  F("ctanhf", ctanhf(w)); F("casinhf", casinhf(w)); F("cacoshf", cacoshf(w)); F("catanhf", catanhf(w));
  F("conjf cprojf", conjf(cprojf(w))); F("cexpf big", cexpf(CMPLXF(100.0f, 0.5f)));
  snprintf(b, sizeof b, "%.5g %.5g %.5g %.5g", crealf(w), cimagf(w), cabsf(w), cargf(w)); say_s("float parts", b);
  return 0; }

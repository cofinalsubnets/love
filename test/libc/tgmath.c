/* <tgmath.h>: each macro picks its function by its arguments' types, an integer as a double, a
 * complex one to complex.h's. the answer's size names the type it picked, then its value */
#include <tgmath.h>
#include "say.h"

static char b[96];
#define T(nm, e) do { __typeof__(e) v_ = (e); \
  snprintf(b, sizeof b, "%d %.9g", (int) sizeof v_, (double) creal(v_)); say_s(nm, b); } while (0)
#define TC(nm, e) do { __typeof__(e) v_ = (e); \
  snprintf(b, sizeof b, "%d %.9g %.9g", (int) sizeof v_, (double) creal(v_), (double) cimag(v_)); say_s(nm, b); } while (0)

int main(void) {
  float f = 0.5f; double d = 0.5; int n = 2; long l = 3;
  float _Complex fz = 0.5f + 0.25f * I; double _Complex dz = 0.5 + 0.25 * I;
  T("sin f", sin(f)); T("sin d", sin(d)); T("sin int", sin(n)); TC("sin fz", sin(fz)); TC("sin dz", sin(dz));
  T("exp f", exp(f)); TC("exp dz", exp(dz)); T("log int", log(l)); TC("log fz", log(fz));
  T("sqrt f", sqrt(f)); TC("sqrt -1+0i", sqrt(-1.0 + 0.0 * I)); T("tanh f", tanh(f)); TC("atanh fz", atanh(fz));
  T("pow f f", pow(f, f)); T("pow f int", pow(f, n)); T("pow int int", pow(n, n)); TC("pow fz f", pow(fz, f));
  TC("pow f dz", pow(f, dz)); T("fabs f", fabs(-f)); T("fabs fz", fabs(fz)); T("fabs dz", fabs(dz));
  T("atan2 f f", atan2(f, f)); T("atan2 f d", atan2(f, d)); T("hypot f int", hypot(f, n));
  T("fma f f f", fma(f, f, f)); T("fma f f int", fma(f, f, n)); T("fmax int f", fmax(n, f));
  T("cbrt f", cbrt(f)); T("ceil f", ceil(f)); T("floor d", floor(d)); T("round int", round(n));
  T("ldexp f", ldexp(f, 3)); int e; T("frexp f", frexp(f, &e)); say_n("frexp e", e);
  T("ilogb f", ilogb(f)); T("lrint f", lrint(f)); T("llround d", llround(d)); T("scalbn f", scalbn(f, 2));
  T("nextafter f", nextafter(f, 1.0f) - f); T("copysign f d", copysign(f, -d)); T("remainder f", remainder(f, 0.3f));
  int q; T("remquo f", remquo(f, 0.3f, &q)); T("nexttoward f", nexttoward(f, 0.0));
  T("carg f", carg(f)); T("carg dz", carg(dz)); T("creal fz", creal(fz)); T("cimag int", cimag(n));
  TC("conj fz", conj(fz)); TC("conj d", conj(d)); TC("cproj fz", cproj(fz));
  return 0; }

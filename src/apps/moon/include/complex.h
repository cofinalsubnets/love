#pragma once
/* the float and double families, and the long double one where long double is double: past it
 * the type and its arithmetic are there, the functions not, as <math.h>'s long double ones are not */
#define complex _Complex
#define _Complex_I (__extension__ 1.0iF)
#undef I
#define I _Complex_I
/* the parts laid as they are, so an infinite or nan part stays itself. not a constant expression */
#define CMPLX(x, y) ((union { double _Complex __z; double __p[2]; }) { .__p = { (x), (y) } }.__z)
#define CMPLXF(x, y) ((union { float _Complex __z; float __p[2]; }) { .__p = { (x), (y) } }.__z)
#define CMPLXL(x, y) ((union { long double _Complex __z; long double __p[2]; }) { .__p = { (x), (y) } }.__z)
double creal(double _Complex), cimag(double _Complex), cabs(double _Complex), carg(double _Complex);
double _Complex conj(double _Complex), cproj(double _Complex);
double _Complex cexp(double _Complex), clog(double _Complex), csqrt(double _Complex);
double _Complex cpow(double _Complex, double _Complex);
double _Complex csin(double _Complex), ccos(double _Complex), ctan(double _Complex);
double _Complex casin(double _Complex), cacos(double _Complex), catan(double _Complex);
double _Complex csinh(double _Complex), ccosh(double _Complex), ctanh(double _Complex);
double _Complex casinh(double _Complex), cacosh(double _Complex), catanh(double _Complex);
float crealf(float _Complex), cimagf(float _Complex), cabsf(float _Complex), cargf(float _Complex);
float _Complex conjf(float _Complex), cprojf(float _Complex);
float _Complex cexpf(float _Complex), clogf(float _Complex), csqrtf(float _Complex);
float _Complex cpowf(float _Complex, float _Complex);
float _Complex csinf(float _Complex), ccosf(float _Complex), ctanf(float _Complex);
float _Complex casinf(float _Complex), cacosf(float _Complex), catanf(float _Complex);
float _Complex csinhf(float _Complex), ccoshf(float _Complex), ctanhf(float _Complex);
float _Complex casinhf(float _Complex), cacoshf(float _Complex), catanhf(float _Complex);
#if __LDBL_MANT_DIG__ == __DBL_MANT_DIG__
long double creall(long double _Complex), cimagl(long double _Complex), cabsl(long double _Complex);
long double cargl(long double _Complex);
long double _Complex conjl(long double _Complex), cprojl(long double _Complex);
long double _Complex cexpl(long double _Complex), clogl(long double _Complex), csqrtl(long double _Complex);
long double _Complex cpowl(long double _Complex, long double _Complex);
long double _Complex csinl(long double _Complex), ccosl(long double _Complex), ctanl(long double _Complex);
long double _Complex casinl(long double _Complex), cacosl(long double _Complex), catanl(long double _Complex);
long double _Complex csinhl(long double _Complex), ccoshl(long double _Complex), ctanhl(long double _Complex);
long double _Complex casinhl(long double _Complex), cacoshl(long double _Complex), catanhl(long double _Complex);
#endif

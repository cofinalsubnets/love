/* complex arithmetic in a static initializer folds: + - * /, a negation, a real into a complex,
 * a part read, float complex over float complex and over a real, mixed with a double. values are
 * exact, so gcc's exact folding and the run time's steps agree. bits name the failing check,
 * 0 passes */
static double _Complex s1 = 1.0 + 2.0i;
static double _Complex s2 = (1.0 + 2.0i) * (3.0 - 1.0i);
static double _Complex s3 = (3.0 + 1.0i) / (1.0 + 1.0i);
static double _Complex s4 = (4.0 + 2.0i) / (2.0i);
static double _Complex s5 = -(1.0 + 2.0i);
static float _Complex s6 = 2.0i;
static double _Complex s7 = 1.0;
static double _Complex s8 = (double _Complex) 3;
static float _Complex s9 = __builtin_complex(1.5f, 2.0f) * __builtin_complex(2.0f, 0.5f);
static float _Complex s10 = __builtin_complex(3.0f, 1.5f) / 1.5f;
static double _Complex s11 = (6.0 + 3.0i) / 3;
static double s12 = __real__ ((1.0 + 2.0i) * 2.0i);
static double s13 = __imag__ (3.0 - 2.0i);
static double _Complex s14 = -(0.0 + 0.0i);
static double _Complex s15 = __builtin_complex(1.0f, 2.0f) + 0.5;
static float _Complex s16 = __builtin_complex(1.0f, 4.0f) / __builtin_complex(1.0f, 1.0f);
static double _Complex s17[2] = { 1.0 - 1.0i, (2.0 + 2.0i) * (2.0 - 2.0i) };
static int is(double _Complex z, double re, double im) { return __real__ z == re && __imag__ z == im; }
static int isf(float _Complex z, float re, float im) { return __real__ z == re && __imag__ z == im; }
int main(void)
{
  int r = 0;
  r |= !is(s1, 1, 2) << 0;
  r |= !is(s2, 5, 5) << 1;
  r |= !is(s3, 2, -1) << 2;
  r |= !is(s4, 1, -2) << 3;
  r |= !is(s5, -1, -2) << 4;
  r |= !isf(s6, 0, 2) << 5;
  r |= !(is(s7, 1, 0) && is(s8, 3, 0)) << 6;
  r |= !isf(s9, 2, 4.75f) << 7;
  r |= !isf(s10, 2, 1) << 8;
  r |= !is(s11, 2, 1) << 9;
  r |= !(s12 == -4 && s13 == -2) << 10;
  r |= !(1 / __real__ s14 < 0 && 1 / __imag__ s14 < 0) << 11;
  r |= !is(s15, 1.5, 2) << 12;
  r |= !isf(s16, 2.5f, 1.5f) << 13;
  r |= !(is(s17[0], 1, -1) && is(s17[1], 8, 0)) << 14;
  return r;
}

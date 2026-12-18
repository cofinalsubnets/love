/* gcc's __builtin_complex and __real__ / __imag__: a complex from two parts of one floating type,
 * a constant where both are, so a static one lays, an infinite or nan part kept; a part read and
 * written as an lvalue; a real's own value, and its zero after its operand runs. bits name the
 * failing check, 0 passes */
static double _Complex sa = __builtin_complex(1.5, -2.0);
static float _Complex sf = __builtin_complex(0.25f, 4.0f);
static double _Complex sn = __builtin_complex(__builtin_inf(), __builtin_nan(""));
static double _Complex sz = __builtin_complex(-0.0, 0.0);
__attribute__((noinline)) double _Complex mk(double x, double y) { return __builtin_complex(x, y); }
__attribute__((noinline)) int bump(int *k) { return ++*k; }
int main(void)
{
  int r = 0;
  r |= !(__real__ sa == 1.5 && __imag__ sa == -2.0) << 0;
  r |= !(__real__ sf == 0.25f && __imag__ sf == 4.0f && sizeof __real__ sf == sizeof (float)) << 1;
  double ni = __imag__ sn;
  r |= !(__real__ sn > 1e308 && ni != ni) << 2;
  r |= !(1 / __real__ sz < 0 && 1 / __imag__ sz > 0) << 3;
  volatile double a = 3, b = -4;
  double _Complex z = mk(a, b);
  r |= !(__real__ z == 3 && __imag__ z == -4) << 4;
  __real__ z = 7;
  __imag__ z += 1;
  r |= !(__real__ z == 7 && __imag__ z == -3) << 5;
  double _Complex *p = &z;
  __imag__ *p = 9;
  r |= !(__imag__ z == 9 && __real__ *p == 7) << 6;
  int k = 5;
  r |= !(__real__ k == 5 && __imag__ bump(&k) == 0 && k == 6) << 7;
  float x = 2.5f;
  r |= !(__real__ x == 2.5f && __imag__ x == 0 && sizeof __imag__ x == sizeof (float)) << 8;
  return r;
}

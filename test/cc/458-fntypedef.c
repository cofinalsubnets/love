/* a function declared through a function typedef takes its prototype: arguments convert to
   the parameter types, at file scope and at block scope */
typedef double fd(double);
typedef long fl(long, int);
typedef float ff(float, ...);
typedef unsigned char fc(unsigned char);

fd half;
fl mix;
ff fsum;
fc low;

static volatile int one = 1, wide = 0x1ff;
static volatile double frac = 2.75;

int main(void)
{
  int r = 0;
  r += half(one) == 0.5;                 /* an int becomes 1.0 */
  r += half(7) == 3.5;
  r += mix(one, frac) == 12;             /* a double becomes 2 */
  r += fsum(one + 2, 9) == 3;            /* a named float before the ... */
  r += low(wide) == 0xff;                /* an int narrows */
  {
    fd half;
    fl mix;
    r += half(one + 4) == 2.5;
    r += mix(3, frac + 2) == 34;
  }
  return r;                              /* 7 */
}

/* the bodies under other C names, so the calls above see the typedefs alone */
double half_(double) __asm__("half");
long mix_(long, int) __asm__("mix");
float fsum_(float, ...) __asm__("fsum");
unsigned char low_(unsigned char) __asm__("low");
double half_(double x) { return x / 2; }
long mix_(long a, int b) { return a * 10 + b; }
float fsum_(float a, ...) { return a; }
unsigned char low_(unsigned char c) { return c; }

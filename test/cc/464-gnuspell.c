/* gcc's spellings: __complex__ and __complex for _Complex, an imaginary integer literal,
   the obsolete `name: v` designator, complex == and !=, static complex constants */
struct foo { char a, b, c; };
static struct foo X = { c: 'C', a: 'A' };
static __complex__ double z = 1 + 2i;
static __complex float zf = 1.5f - 2.5fi;
static __complex__ double zr = 3;
static int n;
static __complex float next(void) { n++; return 3.0f + 4.0fi; }

int main(void)
{
  __complex double w = 1.0;
  __complex__ float f = 3 + 4i;
  static __complex__ double zs = 2;
  int r = 0;
  r += X.a == 'A' && X.b == 0 && X.c == 'C';
  r += __real__ z == 1 && __imag__ z == 2;
  r += w == 1.0 && 1 == w && w != z && !(w != 1);
  r += f == next() && n == 1 && next() != z && n == 2;
  r += (__complex__ double) 0.0 == (__complex__ double) -0.0;
  r += __real__ zf == 1.5f && __imag__ zf == -2.5f && zr == 3 && zs == 2;
  return r;                              /* 6 */
}

/* rows gcc's c-torture/execute caught: a signed << wraps in its type, a block-scope extern
   hides a local, va_end's operand is evaluated, and __builtin_types_compatible_p takes an
   array of unknown length for any length */
#include <stdarg.h>

static volatile int x = 128;
/* -256 at any int width: 128 shifted to the sign bit is INT_MIN */
#define W (8 * (int) sizeof (int))
static int shr(int n) { return (n << (W - 8)) / (1 << (W - 9)); }

int v = 3;
static long hide(void)
{
  int v = 4;
  long r = v;
  {
    extern int v;
    r = r * 10 + v;
    { int v = 5; r = r * 10 + v; }
    r = r * 10 + v;
  }
  return r * 10 + v;                     /* 43534 */
}

static int sum(int n, ...)
{
  va_list a[2], *p = a;
  int s = 0;
  va_start (a[0], n);
  for (int i = 0; i < n; i++) s += va_arg (a[0], int);
  va_end (*p++);
  return s * 10 + (int) (p - a);         /* 61 */
}

int main(void)
{
  int r = 0;
  r += shr(x) == -256;
  r += hide() == 43534;
  r += sum(3, 1, 2, 3) == 61;
  r += __builtin_types_compatible_p (int[5], int[]) && !__builtin_types_compatible_p (int[5], int[6])
       && __builtin_types_compatible_p (int (*)[5], int (*)[]);
  return r;                              /* 4 */
}

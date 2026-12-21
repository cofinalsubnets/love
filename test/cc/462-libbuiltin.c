/* gcc's library builtins call their libc names, declared as gcc has them when nothing else
   is; its classifying ones answer by their operand's type, the type-generic ones too */
static volatile double nz = -0.0, one = 1.0, big = 1e308;
static volatile float fone = 1.0f;
static volatile long double lnz = -0.0L;

int main(void)
{
  char b[8];
  int r = 0;
  double inf = big * 10, nan = inf - inf;
  r += __builtin_abs(-3) == 3 && __builtin_labs(-4L) == 4;
  r += *__builtin_strchr("abc", 'b') == 'b' && __builtin_strncpy(b, "xy", 3) == b && b[1] == 'y';
  r += __builtin_copysign(one, nz) == -1.0;
  r += __builtin_signbit(nz) != 0 && __builtin_signbit(one) == 0 && __builtin_signbit(lnz) != 0 && __builtin_signbitf(-fone) != 0;
  r += __builtin_isnan(nan) && !__builtin_isnan(fone) && __builtin_isinff((float) inf) && !__builtin_isinff(fone);
  r += __builtin_finite(one) && !__builtin_finite(inf) && __builtin_isinf(inf);
  if (r != 6) __builtin_abort();
  return r;                              /* 6 */
}

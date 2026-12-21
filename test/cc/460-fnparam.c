/* a parameter of function type, `T ()` or `T (double)`, is a pointer to it */
double ap(double (), double);
double ap2(double (double), double);
long ap3(long (*)(), long);

static double twice(double x) { return 2 * x; }
static long inc(long x) { return x + 1; }
static volatile double three = 3;

int main(void)
{
  int r = 0;
  r += ap((double (*)()) twice, three) == 6;
  r += ap2(twice, three + 1) == 8;
  r += ap3((long (*)()) inc, 41) == 42;
  return r;                              /* 3 */
}

/* the bodies under other C names, so the calls above see the prototypes alone */
double ap_(double (*)(double), double) __asm__("ap");
double ap2_(double (*)(double), double) __asm__("ap2");
long ap3_(long (*)(long), long) __asm__("ap3");
double ap_(double (*f)(double), double x) { return f(x); }
double ap2_(double (*f)(double), double x) { return f(x); }
long ap3_(long (*f)(long), long x) { return f(x); }

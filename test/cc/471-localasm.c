/* an asm label inside a function: a static's names its symbol, an extern's and a function's
   name the file-scope one, an automatic's is ignored */
int real_z __asm__("zsym") = 5;
int twice_impl(int x) { return 2 * x; }

static int __attribute__((noinline)) counter(void)
{
  static int n __asm__("counter_n") = 10;
  return ++n;
}

static int __attribute__((noinline)) reads(void)
{
  extern int z __asm__("zsym");
  return z;
}

static int __attribute__((noinline)) calls(int v)
{
  int twice(int) __asm__("twice_impl");
  return twice(v);
}

static int __attribute__((noinline)) autos(int v)
{
  int k __asm__("k_ignored") = v + 1;
  return k;
}

int main(void)
{
  int r = 0;
  r += counter() == 11;
  r += counter() == 12;
  r += reads() == 5;                   /* real_z, by zsym */
  r += calls(4) == 8;
  r += autos(6) == 7;
  return r;                            /* 5 */
}

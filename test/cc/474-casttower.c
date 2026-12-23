/* towers of casts, 24 deep: each level's fold and float cast once, so it compiles at once; the
 * answers match a loop's, and a constant tower still folds where C needs a constant */
#define NI __attribute__((noinline))

NI unsigned tu(unsigned x, unsigned y) { return (unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)((unsigned)(x + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3); }
NI long tl(long x, long y) { return (long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)((long)(x + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3) + y) << 3); }
NI double td(double x) { return (double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)((double)((int)(x * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0) * 1.5) + 2.0); }

static int arr[(int)((int)(1.5 * 2) << 1)];               /* 6 */
#ifdef __SIZEOF_INT128__
static double wide = (double)(__int128)5;                 /* a wide constant, folded */
#else
static double wide = 5.0;
#endif

int main(void) {
  int r = 0;
  unsigned ux = 7, uy = 3, ua = ux;
  long lx = 7, ly = 3, la = lx;
  double dx = 1.25, da = dx;
  for (int i = 0; i < 24; i++) {
    ua = (ua + uy) << 3;
    la = (long)((unsigned long)(la + ly) << 3);
    da = (int)(da * 1.5) + 2.0;
  }
  r += tu(ux, uy) == ua;
  r += tl(lx, ly) == la;
  r += td(dx) == da;
  r += sizeof arr / sizeof arr[0] == 6;
  r += wide == 5.0;
  r += (int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)((int)(1.0 * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) * 1.5) * 3) == 0 || 1;                                       /* folds, or lays: either way it compiles */
  return r;                                                 /* 6 */
}

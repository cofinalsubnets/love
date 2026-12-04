/* va_arg of float and double structs, complex values and structs past 16 bytes */
#define R(c, t) ((t *)&(c))[0]
#define I(c, t) ((t *)&(c))[1]
struct f1 { float a; }; struct f3 { float a, b, c; }; struct f4 { float a[4]; }; struct f5 { float a[5]; };
struct d2 { double a, b; }; struct d3 { double a, b, c; };
struct cfs { float _Complex z; float b; };
struct s24 { long a, b, c; }; struct s17 { signed char a[17]; };
__attribute__((noinline)) double take(int n, ...) {
  __builtin_va_list ap; __builtin_va_start(ap, n); double s = 0;
  for (int i = 0; i < n; i++) {
    struct f1 x1 = __builtin_va_arg(ap, struct f1); struct f3 x3 = __builtin_va_arg(ap, struct f3);
    struct f4 x4 = __builtin_va_arg(ap, struct f4); struct f5 x5 = __builtin_va_arg(ap, struct f5);
    struct d2 y2 = __builtin_va_arg(ap, struct d2); struct d3 y3 = __builtin_va_arg(ap, struct d3);
    float _Complex cf = __builtin_va_arg(ap, float _Complex); double _Complex cd = __builtin_va_arg(ap, double _Complex);
    struct cfs z = __builtin_va_arg(ap, struct cfs); struct s24 l = __builtin_va_arg(ap, struct s24);
    struct s17 q = __builtin_va_arg(ap, struct s17);
    s = s * 2 + x1.a + x3.a + 2 * x3.b + 3 * x3.c + x4.a[0] + x4.a[3] + x5.a[0] + x5.a[4]
          + y2.a + 2 * y2.b + y3.a + y3.c + R(cf, float) + 2 * I(cf, float) + R(cd, double) + 2 * I(cd, double)
          + R(z.z, float) + I(z.z, float) + z.b + l.a + l.c + q.a[0] + q.a[16];
  }
  __builtin_va_end(ap); return s;
}
int main(void) {
  struct f1 x1 = {1.5f}; struct f3 x3 = {1, 2, 3}; struct f4 x4 = {{4, 5, 6, 7}}; struct f5 x5 = {{8, 9, 10, 11, 12}};
  struct d2 y2 = {13, 14}; struct d3 y3 = {15, 16, 17}; float _Complex cf = 18 + 19 * 1.0if; double _Complex cd = 20 + 21 * 1.0i;
  struct cfs z = {22 + 23 * 1.0if, 24}; struct s24 l = {25, 26, 27}; struct s17 q = {{28}}; q.a[16] = 29;
  /* each check that misses adds 1 to the exit code */
  return (take(1, x1, x3, x4, x5, y2, y3, cf, cd, z, l, q) != 415.5)
       + (take(2, x1, x3, x4, x5, y2, y3, cf, cd, z, l, q, x1, x3, x4, x5, y2, y3, cf, cd, z, l, q) != 1246.5);
}

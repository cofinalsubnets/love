/* file-scope long doubles from int, float, double and long double literals: each equals its
   conversion at run time */
struct s { int k; long double a; char c; long double b; };

long double ld_d = 31.1, ld_f = 2.5f, ld_i = 7, ld_l = 31.1L, ld_n = -0.375, ld_x = 1e30, ld_e = 1.0 / 3;
long double ar[4] = { 1.5, 2, 0.1f, 3.25L };
struct s st = { 5, 32.2, 'q', -1e-5 };
double dd = 31.1L;
float ff = 0.1L;

static volatile double vd[] = { 31.1, 2.5, -0.375, 1e30, 1.5, 0.1, 32.2, -1e-5 };
static volatile float vf = 0.1f;
static volatile long double vl = 31.1L, v3 = 3.25L;

int main(void)
{
  int r = 0;
  r |= (ld_d != (long double)vd[0]) << 0;
  r |= (ld_f != (long double)vd[1]) << 1;
  r |= (ld_i != 7) << 2;
  r |= (ld_l != vl) << 3;
  r |= (ld_n != (long double)vd[2]) << 4;
  r |= (ld_x != (long double)vd[3]) << 5;
  r |= (ld_e != 1.0 / 3) << 6;
  r |= (ar[0] != (long double)vd[4] || ar[1] != 2 || ar[2] != (long double)vf || ar[3] != v3) << 7;
  r |= (st.k != 5 || st.a != (long double)vd[6] || st.c != 'q' || st.b != (long double)vd[7]) << 8;
  r |= (dd != (double)vl) << 9;
  r |= (ff != (float)(long double)0.1L) << 10;
  return r ? r % 251 + 1 : 42;
}

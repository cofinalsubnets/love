/* selects with calm integer arms: signed and unsigned compares, narrow and wide, pointer arms,
 * an arm that is the destination, nested selects, a float condition, and a compare the select
 * shares with a branch. the answer is the first form that disagrees */
#define NI __attribute__((noinline))
NI static long long smax(long long a, long long b) { return a > b ? a : b; }
NI static unsigned long long umin(unsigned long long a, unsigned long long b) { return a < b ? a : b; }
NI static int imax(int a, int b) { return a >= b ? a : b; }
NI static unsigned long ucl(unsigned long a, unsigned long hi) { return a > hi ? hi : a; }
NI static int clamp(int x, int lo, int hi) { return x < lo ? lo : x > hi ? hi : x; }
NI static const char *pick(const char *p, const char *q, int c) { return c ? p : q; }
NI static long self(long x, long y) { x = y < 0 ? x : y; x = x > 100 ? 100 : x; return x; }
NI static int fsel(double a, double b, int x, int y) { return a < b ? x : y; }
NI static int nan(double a, int x, int y) { return a == a ? x : y; }
NI static int both(int a, int b) { int m = a < b ? a : b; if (a < b) m += 1000; return m; }
NI static long step(long a, long b, long c) { return (a < b ? a + 1 : b - 1) + (c ? a : -a); }
NI static int count(const int *v, int n, int k) {
  int c = 0, best = v[0];
  for (int i = 0; i < n; i++) { c += v[i] > k ? 1 : 0; best = v[i] > best ? v[i] : best; }
  return c * 100 + best; }
NI static short narrow(short a, signed char b, unsigned char c) { return a < b ? b : c; }
int main(void) {
  static const int v[] = { 3, -7, 12, 5, 12, 0, 9 };
  double z = 0.0;
  if (smax(-5, 3) != 3 || smax(7, -9) != 7 || smax(-(1LL << 40), 1) != 1) return 1;
  if (umin(-1ULL, 3) != 3 || umin(2, 1ULL << 63) != 2) return 2;
  if (imax(-32767 - 1, 32767) != 32767 || imax(4, 4) != 4) return 3;
  if (ucl(4000000000ul, 7) != 7 || ucl(3, 7) != 3) return 4;
  if (clamp(-3, 0, 9) != 0 || clamp(12, 0, 9) != 9 || clamp(5, 0, 9) != 5) return 5;
  if (*pick("a", "b", 1) != 'a' || *pick("a", "b", 0) != 'b') return 6;
  if (self(5, -1) != 5 || self(5, 300) != 100 || self(5, 42) != 42) return 7;
  if (fsel(1.5, 2.5, 8, 9) != 8 || fsel(2.5, 1.5, 8, 9) != 9) return 8;
  if (nan(1.0, 1, 2) != 1 || nan(z / z, 1, 2) != 2) return 9;
  if (both(2, 5) != 1002 || both(5, 2) != 2) return 10;
  if (step(1, 2, 1) != 3 || step(3, 2, 0) != -2) return 11;
  if (count(v, 7, 4) != 412) return 12;
  if (narrow(-300, -2, 200) != -2 || narrow(5, -2, 200) != 200) return 13;
  return 0; }

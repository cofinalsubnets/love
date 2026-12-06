/* a dense switch each way a table jump is reached: holes and fall-through, a negative base, a
 * key past 32 bits, cases that loop back, and a switch into a loop's middle. the answer is the
 * first form that disagrees */
__attribute__((noinline)) static int dense(int x) {
  switch (x) { case 0: return 11; case 1: return 22; case 2: x += 5; case 3: return x * 3;
    case 5: return 55; case 6: return 66; case 7: return 77; case 9: return 99; default: return -1; } }
__attribute__((noinline)) static int neg(long x) {
  switch (x) { case -3: return 1; case -2: return 2; case -1: return 3; case 0: return 4; case 1: return 5;
    case 2: return 6; case 4: return 7; } return 0; }
__attribute__((noinline)) static int wide(unsigned long long x) {
  switch (x) { case 10: return 1; case 11: return 2; case 12: return 3; case 13: return 4; case 14: return 5;
    case 15: return 6; } return 0; }
__attribute__((noinline)) static long vm(const unsigned char *p) {
  long a = 0, s[4]; int sp = 0;
  for (;;) switch (*p++) {
    case 0: return a;
    case 1: a += *p++; continue;
    case 2: a *= 3; break;
    case 3: s[sp++] = a; continue;
    case 4: a ^= s[--sp]; break;
    case 5: a -= 7; continue;
    case 6: if (a & 1) { a >>= 1; continue; } a++; break;
    case 7: a = -a;
    case 8: a += 100; break;
    default: a = a * 31 + p[-1]; } }
__attribute__((noinline)) static void duff(char *to, const char *from, int n) {
  int k = (n + 7) / 8;
  switch (n % 8) { case 0: do { *to++ = *from++; case 7: *to++ = *from++; case 6: *to++ = *from++;
    case 5: *to++ = *from++; case 4: *to++ = *from++; case 3: *to++ = *from++; case 2: *to++ = *from++;
    case 1: *to++ = *from++; } while (--k > 0); } }
int main(void) {
  static const signed char dw[] = {-1, -1, 11, 22, 21, 9, -1, 55, 66, 77, -1, 99, -1, -1};
  static const signed char nw[] = {0, 0, 1, 2, 3, 4, 5, 6, 0, 7, 0, 0};
  static const unsigned char prog[] = {1, 9, 2, 3, 1, 4, 6, 6, 4, 5, 7, 2, 200, 8, 6, 9, 0};
  static const char src[] = "the quick brown fox jumps over the lazy dog";
  char b[48];
  for (int i = 0; i < 14; i++) if (dense(i - 2) != dw[i]) return 1;
  for (int i = 0; i < 12; i++) if (neg(i - 5) != nw[i]) return 2;
  if (wide(12) != 3 || wide(0x10000000cULL) != 0 || wide(15) != 6 || wide(9) != 0 || wide(16) != 0) return 3;
  if (vm(prog) != 118522) return 4;
  for (int n = 1; n < 40; n += 5) {
    for (int i = 0; i < 48; i++) b[i] = 0;
    duff(b, src, n);
    for (int i = 0; i < 48; i++) if (b[i] != (i < n ? src[i] : 0)) return 5; }
  return 0; }

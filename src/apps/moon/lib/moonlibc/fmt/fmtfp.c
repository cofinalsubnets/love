#include "../impl.h"

static unsigned long long const bd_p10[9] = {
  1ULL, 10ULL, 100ULL, 1000ULL, 10000ULL, 100000ULL, 1000000ULL, 10000000ULL, 100000000ULL };
/* the digits live in n limbs of nine, the units place at index U; outside them every digit is
 * zero, so any precision prints with no buffer */
static unsigned bd_dig(unsigned long long const *d, int n, int k) {
  if (k < 0 || k >= n * 9) return 0;
  return (unsigned) (d[k / 9] / bd_p10[8 - k % 9] % 10ULL); }
/* both walks carry the live range's bound, so a shift costs the digits that exist */
static int bd_mul2(unsigned long long *d, int lo, int hi, int s) {
  unsigned long long carry = 0;
  int i;
  for (i = hi; i >= 0; i--) {
    if (i < lo && !carry) break;
    unsigned long long cur = (d[i] << s) + carry;
    d[i] = cur % BdB;
    carry = cur / BdB; }
  return i + 1 < lo ? i + 1 : lo; }
static int bd_div2(unsigned long long *d, int n, int lo, int hi, int s) {
  unsigned long long rem = 0, m = 1ULL << s;
  int i;
  for (i = lo; i < n; i++) {
    if (i > hi && !rem) break;
    unsigned long long cur = rem * BdB + d[i];
    d[i] = cur / m;
    rem = cur % m; }
  return i - 1 > hi ? i - 1 : hi; }
/* add v at limb i, carrying toward index 0 */
static int bd_add(unsigned long long *d, int i, unsigned long long v, int lo) {
  for (; v && i >= 0; i--) {
    unsigned long long cur = d[i] + v % BdB;
    v /= BdB;
    if (cur >= BdB) cur -= BdB, v++;
    d[i] = cur;
    if (i < lo) lo = i; }
  return lo; }
/* zero every digit after index k */
static void bd_trunc(unsigned long long *d, int n, int k) {
  int i;
  if (k >= n * 9) return;
  if (k < 0) i = 0;
  else { d[k / 9] -= d[k / 9] % bd_p10[8 - k % 9]; i = k / 9 + 1; }
  for (; i < n; i++) d[i] = 0; }
/* add one at digit index k, carrying toward index 0; the integer limbs keep one spare */
static int bd_inc(unsigned long long *d, int k, int lo) {
  int i = k / 9;
  unsigned long long add = bd_p10[8 - k % 9];
  while (i >= 0) {
    d[i] += add;
    if (d[i] < BdB) break;
    d[i] -= BdB; add = 1; i--; }
  return i >= 0 && i < lo ? i : lo; }
/* round to keep digits through index k: the value is exact, so a tie is real and goes to even */
static int bd_round(unsigned long long *d, int n, int k, int lo) {
  unsigned c = bd_dig(d, n, k + 1);
  int up = c > 5;
  if (c == 5) {
    int j = k + 2, any = 0, lim = (j + 8) / 9 * 9;
    for (; j < lim && j < n * 9; j++) if (bd_dig(d, n, j)) { any = 1; break; }
    if (!any) for (j = lim / 9; j < n; j++) if (d[j]) { any = 1; break; }
    up = any || (bd_dig(d, n, k) & 1); }
  bd_trunc(d, n, k);
  return up ? bd_inc(d, k, lo) : lo; }
/* the index of the most significant nonzero digit, or the units place for a zero */
static int bd_msd(unsigned long long const *d, int n, int lo, int U) {
  for (int i = lo; i < n; i++)
    if (d[i]) { int k = i * 9; while (!bd_dig(d, n, k)) k++; return k; }
  return U; }
/* hex digit j of a fraction left-aligned in the 128 bits fh:fl */
static unsigned fa_dig(unsigned long long fh, unsigned long long fl, int j) {
  int sh = 124 - 4 * j;
  return (unsigned) ((sh >= 64 ? fh >> (sh - 64) : sh ? fl >> sh | fh << (64 - sh) : fl) & 15ULL); }
/* a float's text: the value is (mh:ml) * 2^e2, cls 1 an infinity and 2 a nan; %a reads lead, the
 * fraction fh:fl left-aligned, nhex hex digits of it and the exponent xe. -1 when its digits
 * want a buffer malloc does not give */
static int __fmtfp(void (*put)(void *, int), void *ctx, int neg, int cls,
                   unsigned long long mh, unsigned long long ml, int e2,
                   int lead, unsigned long long fh, unsigned long long fl0, int nhex, int xe,
                   int conv, int prec, int width, int fl) {
  int up = conv == 'E' || conv == 'G' || conv == 'F' || conv == 'A';
  if (up) conv += 32;
  int sgn = __fmtsgn(neg, fl);

  /* the 0 flag does not reach inf and nan: they pad with spaces */
  if (cls) {
    char const *w = cls == 2 ? "nan" : "inf";
    int len = 3 + (sgn ? 1 : 0);
    int pad = width > len ? width - len : 0;
    if (!(fl & FfLeft)) __pad(put, ctx, pad, 32);
    if (sgn) put(ctx, sgn);
    for (int i = 0; i < 3; i++) put(ctx, up ? w[i] - 32 : w[i]);
    if (fl & FfLeft) __pad(put, ctx, pad, 32);
    return 0; }

  /* %a: a subnormal keeps the least exponent with a leading 0, and a fraction rounding past f
     is not renormalised (0.999999 at %.1a is 0x2.0p-1) */
  if (conv == 'a') {
    int nd = nhex;
    if (prec >= 0 && prec < nhex) {
      nd = prec;
      unsigned g = fa_dig(fh, fl0, nd);
      int cnt = 124 - 4 * nd;                         /* the bits under digit nd */
      int rest = cnt >= 64 ? fl0 || (cnt > 64 && fh << (128 - cnt)) : cnt && fl0 << (64 - cnt);
      int odd = nd ? (int) (fa_dig(fh, fl0, nd - 1) & 1) : lead & 1;
      int rup = g > 8 || (g == 8 && (rest || odd));
      int keep = 128 - 4 * nd;                        /* the bits under digit nd - 1 */
      if (keep >= 64) { fl0 = 0; fh = keep == 128 ? 0 : fh >> (keep - 64) << (keep - 64); }
      else fl0 = fl0 >> keep << keep;
      if (rup) {
        if (keep == 128) lead++;
        else if (keep >= 64) { fh += 1ULL << (keep - 64); if (!fh) lead++; }
        else { unsigned long long o = fl0; fl0 += 1ULL << keep; if (fl0 < o && !++fh) lead++; } }
      if (lead == 16) lead = 1, xe += 4; }         /* x87's top nibble carried out: 0x10 is 0x1, four up */
    else if (prec >= 0) nd = prec;                    /* past the fraction, all zeros */
    else while (nd && !fa_dig(fh, fl0, nd - 1)) nd--;
    int pt = nd > 0 || (fl & FfAlt);
    int ax = xe < 0 ? -xe : xe;
    int nx = 1; for (int t = ax; t >= 10; t /= 10) nx++;
    int len = (sgn ? 1 : 0) + 2 + 1 + (pt ? 1 + nd : 0) + 2 + nx;
    int pad = width > len ? width - len : 0;
    if (!(fl & (FfLeft | FfZero))) __pad(put, ctx, pad, 32);
    if (sgn) put(ctx, sgn);
    put(ctx, '0'); put(ctx, up ? 'X' : 'x');
    if (!(fl & FfLeft) && (fl & FfZero)) __pad(put, ctx, pad, 48);
    put(ctx, (char) (lead < 10 ? '0' + lead : (up ? 55 : 87) + lead));   /* x87's lead is its top nibble */
    if (pt) {
      put(ctx, '.');
      for (int j = 0; j < nd; j++) {
        unsigned h = j < nhex ? fa_dig(fh, fl0, j) : 0;
        put(ctx, h < 10 ? '0' + h : (up ? 55 : 87) + h); } }
    put(ctx, up ? 'P' : 'p');
    put(ctx, xe < 0 ? '-' : '+');
    for (int t = nx; t; t--) { int q = ax; for (int u = 1; u < t; u++) q /= 10; put(ctx, '0' + q % 10); }
    if (fl & FfLeft) __pad(put, ctx, pad, 32);
    return 0; }

  /* the limbs this value's digits need: the integer digits of the significand or the value,
     whichever is longer, a spare for a carry, and e2's fraction digits, exact */
  int nb = 0;
  for (unsigned long long t = mh ? mh : ml; t; t >>= 1) nb++;
  if (mh) nb += 64;
  int top = nb + (e2 > 0 ? e2 : 0), idig = (int) ((long long) top * 30103 / 100000) + 2;
  int I = idig / 9 + 2, n = I + (e2 < 0 ? -e2 / 9 + 2 : 0), U = I * 9 - 1;
  unsigned long long sb[BdN], *bd = n <= BdN ? sb : malloc((size_t) n * sizeof *bd);
  if (!bd) return -1;
  for (int i = 0; i < n; i++) bd[i] = 0;
  int lo = I - 1, hi = I - 1;
  if (mh) { lo = bd_add(bd, I - 1, mh, lo); lo = bd_mul2(bd, lo, hi, 30); lo = bd_mul2(bd, lo, hi, 30); lo = bd_mul2(bd, lo, hi, 4); }
  lo = bd_add(bd, I - 1, ml, lo);
  for (int s = e2; s > 0; ) { int k = s > 30 ? 30 : s; lo = bd_mul2(bd, lo, hi, k); s -= k; }
  for (int s = -e2; s > 0; ) { int k = s > 30 ? 30 : s; hi = bd_div2(bd, n, lo, hi, k); s -= k; }

  int msd = bd_msd(bd, n, lo, U);
  int fprec, cut, strip = 0;
  if (conv == 'g') {
    int p = prec < 0 ? 6 : prec ? prec : 1;
    lo = bd_round(bd, n, msd + p - 1, lo);
    msd = bd_msd(bd, n, lo, U);                  /* 999 -> 1000 moves it */
    int dexp = U - msd;
    conv = (dexp < -4 || dexp >= p) ? 'e' : 'f';
    fprec = conv == 'e' ? p - 1 : p - 1 - dexp;
    if (fprec < 0) fprec = 0;
    strip = !(fl & FfAlt); }
  else {
    fprec = prec < 0 ? 6 : prec;
    cut = conv == 'e' ? msd + fprec : U + fprec;
    lo = bd_round(bd, n, cut, lo);
    msd = bd_msd(bd, n, lo, U); }

  /* one digit at msd for %e, else the integer part, at least the units place's 0 */
  int i0 = conv == 'e' ? msd : msd < U ? msd : U;
  int i1 = conv == 'e' ? msd : U;
  if (strip) while (fprec && !bd_dig(bd, n, i1 + fprec)) fprec--;
  int pt = fprec > 0 || (fl & FfAlt);
  int xd = U - msd, ax = xd < 0 ? -xd : xd, nx = 1;
  for (int t = ax; t >= 10; t /= 10) nx++;
  if (nx < 2) nx = 2;                            /* the exponent shows two */

  int len = (sgn ? 1 : 0) + (i1 - i0 + 1) + (pt ? 1 + fprec : 0)
          + (conv == 'e' ? 2 + nx : 0);
  int pad = width > len ? width - len : 0;
  if (!(fl & (FfLeft | FfZero))) __pad(put, ctx, pad, 32);
  if (sgn) put(ctx, sgn);
  if (!(fl & FfLeft) && (fl & FfZero)) __pad(put, ctx, pad, 48);
  for (int k = i0; k <= i1; k++) put(ctx, '0' + bd_dig(bd, n, k));
  if (pt) { put(ctx, '.');
            for (int j = 1; j <= fprec; j++) put(ctx, '0' + bd_dig(bd, n, i1 + j)); }
  if (conv == 'e') {
    put(ctx, up ? 'E' : 'e');
    put(ctx, xd < 0 ? '-' : '+');
    for (int t = nx; t; t--) { int q = ax; for (int u = 1; u < t; u++) q /= 10; put(ctx, '0' + q % 10); } }
  if (fl & FfLeft) __pad(put, ctx, pad, 32);
  if (bd != sb) free(bd);
  return 0; }
static void __fmtflo(void (*put)(void *, int), void *ctx, double v, int conv,
                     int prec, int width, int fl) {
  unsigned long long bits;
  memcpy(&bits, &v, sizeof bits);
  int be = (int) ((bits >> 52) & 0x7ffULL);
  unsigned long long man = bits & 0xfffffffffffffULL;
  __fmtfp(put, ctx, (int) (bits >> 63), be == 0x7ff ? (man ? 2 : 1) : 0,
          0, be ? man | 0x10000000000000ULL : man, be ? be - 1075 : -1074,
          be ? 1 : 0, man << 12, 0, 13, be ? be - 1023 : man ? -1022 : 0, conv, prec, width, fl); }
#if __LDBL_MANT_DIG__ == 113
/* binary128's: the same text from its 113 bits; a buffer refused prints the double it rounds to */
static void __fmtldbl(void (*put)(void *, int), void *ctx, long double v, int conv,
                      int prec, int width, int fl) {
  union { long double f; struct { unsigned long long lo, hi; } w; } u;
  u.f = v;
  int be = (int) ((u.w.hi >> 48) & 0x7fffULL);
  unsigned long long fh = u.w.hi & 0xffffffffffffULL, f0 = u.w.lo;
  int cls = be == 0x7fff ? (fh || f0 ? 2 : 1) : 0;
  if (__fmtfp(put, ctx, (int) (u.w.hi >> 63), cls, be ? fh | 0x1000000000000ULL : fh, f0,
              be ? be - 16495 : -16494, be ? 1 : 0, fh << 16 | f0 >> 48, f0 << 16, 28,
              be ? be - 16383 : fh || f0 ? -16382 : 0, conv, prec, width, fl) < 0)
    __fmtflo(put, ctx, (double) v, conv, prec, width, fl); }
#elif __LDBL_MANT_DIG__ == 64
/* x87's: its 64 bits, the integer bit explicit; %a leads with the top nibble, as glibc's does */
static void __fmtldbl(void (*put)(void *, int), void *ctx, long double v, int conv,
                      int prec, int width, int fl) {
  union { long double f; struct { unsigned long long m; unsigned short se; } w; } u;
  u.f = v;
  int be = u.w.se & 0x7fff;
  unsigned long long m = u.w.m;
  int cls = be == 0x7fff ? (m << 1 ? 2 : 1) : 0;
  if (__fmtfp(put, ctx, u.w.se >> 15, cls, 0, m, be ? be - 16446 : -16445, (int) (m >> 60), m << 4, 0, 15,
              be ? be - 16386 : m ? -16385 : 0, conv, prec, width, fl) < 0)
    __fmtflo(put, ctx, (double) v, conv, prec, width, fl); }
#endif
/* the float conversions' one door: v the double, or under %L the long double where one is wider */
void __fmt_fp(void (*put)(void *, int), void *ctx, void const *v, int ld, int conv,
              int prec, int width, int fl) {
#if __LDBL_MANT_DIG__ == 113 || __LDBL_MANT_DIG__ == 64
  if (ld) { __fmtldbl(put, ctx, *(long double const *) v, conv, prec, width, fl); return; }
#endif
  (void) ld;
  __fmtflo(put, ctx, *(double const *) v, conv, prec, width, fl); }

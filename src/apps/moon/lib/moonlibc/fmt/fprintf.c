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
/* one directive, parsed: its value's place (pos, 0 = the next argument), the width and the
 * precision -- or the argument each comes from (wa/pa: -1 the next, n the n-th) -- the length
 * (H hh, h, l for every word-wide one, Q for the 64-bit ones, L) and the conversion */
struct __fsp { int fl, width, prec, wa, pa, pos, len, conv; };
static char const *__fdigits(char const *f, int *n) {
  *n = 0; while (*f >= '0' && *f <= '9') *n = *n * 10 + (*f++ - 48);
  return f; }
/* an argument's number, *N$ or N$; zero when the text is not one */
static char const *__fargno(char const *f, int *n) {
  char const *q = __fdigits(f, n);
  if (*q == '$' && *n) return q + 1;
  *n = 0; return f; }
static char const *__fparse(char const *f, struct __fsp *sp) {
  int n;
  sp->fl = 0; sp->width = 0; sp->prec = -1; sp->wa = 0; sp->pa = 0; sp->len = 0;
  f = __fargno(f, &sp->pos);
  for (; ; f++) {                          /* flags: all five of them act */
    if (*f == '-') sp->fl |= FfLeft;
    else if (*f == '0') sp->fl |= FfZero;
    else if (*f == '+') sp->fl |= FfPlus;
    else if (*f == ' ') sp->fl |= FfSpc;
    else if (*f == '#') sp->fl |= FfAlt;
    else break; }
  if (*f == '*') { f = __fargno(f + 1, &n); sp->wa = n ? n : -1; }
  else f = __fdigits(f, &sp->width);
  if (*f == '.') {
    f++;
    if (*f == '*') { f = __fargno(f + 1, &n); sp->pa = n ? n : -1; }
    else f = __fdigits(f, &sp->prec); }
  if (*f == 'h') { f++; sp->len = 'h'; if (*f == 'h') { f++; sp->len = 'H'; } }
  else if (*f == 'L') { f++; sp->len = 'L'; }
  else if (*f == 'j' || *f == 'q') { f++; sp->len = 'Q'; }
  else if (*f == 'z' || *f == 't') { f++; sp->len = 'l'; }
  else if (*f == 'l') { f++; sp->len = 'l'; if (*f == 'l') { f++; sp->len = 'Q'; } }
  sp->conv = *f;
  return f; }
/* what a directive's value is read as: an int, a word (long, a pointer), a long long, a double, or a
 * long double: binary128's or x87's own, else narrowed to a double */
static int __fkind(struct __fsp const *sp) {
  int c = sp->conv;
  if (c == 's' || c == 'p' || c == 'n') return 'l';
  if (c == 'f' || c == 'F' || c == 'e' || c == 'E' || c == 'g' || c == 'G' || c == 'a' || c == 'A') return sp->len == 'L' ? 'D' : 'd';
  return sp->len == 'l' || sp->len == 'Q' ? sp->len : 'i'; }
/* the arguments: off the va_list in order, or -- once a directive names one by number
 * (POSIX's %n$) -- fetched whole first, each by the kind its directives read it as */
#define FArgMax 64
#if __LDBL_MANT_DIG__ == 113 || __LDBL_MANT_DIG__ == 64
union __farg { long long i; double d; long double q; };
#define FArgQ(v, ap) ((v).q = va_arg(ap, long double))
#else
union __farg { long long i; double d; };
#define FArgQ(v, ap) ((v).d = (double) va_arg(ap, long double))
#endif
struct __fargs { va_list ap; union __farg a[FArgMax + 1]; int npos, next; };
static void __fget(struct __fargs *A, int pos, int kind, union __farg *v) {
  if (A->npos) { *v = pos > 0 && pos <= FArgMax ? A->a[pos] : A->a[0]; return; }
  if (kind == 'd') v->d = va_arg(A->ap, double);
  else if (kind == 'D') FArgQ(*v, A->ap);
  else if (kind == 'Q') v->i = va_arg(A->ap, long long);
  else if (kind == 'l') v->i = va_arg(A->ap, long);
  else v->i = va_arg(A->ap, int); }
/* the count every directive owes (%n reads it, the call answers it), and a sticky failure */
struct __fcount { void (*put)(void *, int); void *ctx; long n; int bad; };
static void __fcput(void *c, int ch) { struct __fcount *k = c; k->n++; k->put(k->ctx, ch); }
static int __fmt(void (*put0)(void *, int), void *ctx0, char const *fmt, va_list ap0) {
  struct __fcount k = { put0, ctx0, 0, 0 };
  void (*put)(void *, int) = __fcput;
  void *ctx = &k;
  struct __fargs A;
  va_copy(A.ap, ap0);
  A.npos = 0;
  struct __fsp sp;
  /* the numbered lane: a first pass learns each argument's kind, then they are read in order */
  for (char const *f = fmt; *f; f++) {
    if (*f != '%') continue;
    if (f[1] == '%') { f++; continue; }
    f = __fparse(f + 1, &sp);
    if (!*f) break;
    if (sp.pos > 0) { A.npos = 1; break; } }
  if (A.npos) {
    int kd[FArgMax + 1], top = 0;
    for (int i = 0; i <= FArgMax; i++) { kd[i] = 0; A.a[i].i = 0; }
    for (char const *f = fmt; *f; f++) {
      if (*f != '%') continue;
      if (f[1] == '%') { f++; continue; }
      f = __fparse(f + 1, &sp);
      if (!*f) break;
      if (sp.wa > 0 && sp.wa <= FArgMax) { kd[sp.wa] = 'i'; if (sp.wa > top) top = sp.wa; }
      if (sp.pa > 0 && sp.pa <= FArgMax) { kd[sp.pa] = 'i'; if (sp.pa > top) top = sp.pa; }
      if (sp.pos > 0 && sp.pos <= FArgMax) { kd[sp.pos] = __fkind(&sp); if (sp.pos > top) top = sp.pos; } }
    for (int i = 1; i <= top; i++) {
      if (kd[i] == 'd') A.a[i].d = va_arg(A.ap, double);
      else if (kd[i] == 'D') FArgQ(A.a[i], A.ap);
      else if (kd[i] == 'i') A.a[i].i = va_arg(A.ap, int);
      else if (kd[i] == 'Q') A.a[i].i = va_arg(A.ap, long long);
      else A.a[i].i = va_arg(A.ap, long); } }
  for (; *fmt; fmt++) {
    if (*fmt != '%') { put(ctx, *fmt); continue; }
    if (fmt[1] == '%') { put(ctx, 37); fmt++; continue; }
    char const *at = fmt;
    fmt = __fparse(fmt + 1, &sp);
    if (!*fmt) { for (; at < fmt; at++) put(ctx, *at); fmt--; continue; }
    int fl = sp.fl, width = sp.width, prec = sp.prec;
    union __farg v;
    if (sp.wa) { __fget(&A, sp.wa, 'i', &v); width = (int) v.i; if (width < 0) { fl |= FfLeft; width = -width; } }
    if (sp.pa) { __fget(&A, sp.pa, 'i', &v); prec = (int) v.i; if (prec < 0) prec = -1; }
    if (fl & FfLeft) fl &= ~FfZero;
    if (fl & FfPlus) fl &= ~FfSpc;         /* + outranks the space */
    int c = sp.conv;
    __fget(&A, sp.pos, __fkind(&sp), &v);
    if (c == 's' && sp.len == 'l') {       /* a wide string in the C locale: ascii, past it EILSEQ */
      int const *w = (int const *) (long) v.i;
      if (!w) w = (int const *) L"(null)";
      int len = 0;
      while (w[len] && (prec < 0 || len < prec)) { if ((unsigned) w[len] > 127) { k.bad = 1; break; } len++; }
      if (k.bad) break;
      int pad = width > len ? width - len : 0;
      if (!(fl & FfLeft)) __pad(put, ctx, pad, 32);
      for (int i = 0; i < len; i++) put(ctx, w[i]);
      if (fl & FfLeft) __pad(put, ctx, pad, 32); }
    else if (c == 's') {
      char const *s = (char const *) (long) v.i;
      if (!s) s = "(null)";
      int len = 0;
      while (s[len] && (prec < 0 || len < prec)) len++;
      int pad = width > len ? width - len : 0;
      if (!(fl & FfLeft)) __pad(put, ctx, pad, 32);
      for (int i = 0; i < len; i++) put(ctx, s[i]);
      if (fl & FfLeft) __pad(put, ctx, pad, 32); }
    else if (c == 'c') {
      if (sp.len == 'l' && (unsigned long) v.i > 127) { k.bad = 1; break; }
      int pad = width > 1 ? width - 1 : 0;
      if (!(fl & FfLeft)) __pad(put, ctx, pad, 32);
      put(ctx, (unsigned char) v.i);
      if (fl & FfLeft) __pad(put, ctx, pad, 32); }
    else if (c == 'd' || c == 'i') {
      long long x = sp.len == 'Q' ? v.i : sp.len == 'l' ? (long) v.i : sp.len == 'h' ? (short) v.i
                  : sp.len == 'H' ? (signed char) v.i : (int) v.i;
      unsigned long long u = (unsigned long long) x;
      int neg = x < 0;
      if (neg) u = 0ULL - u;
      __fmtnum(put, ctx, u, 10, neg, prec, width, fl, 0); }
    else if (c == 'u' || c == 'x' || c == 'X' || c == 'o') {
      unsigned long long u = sp.len == 'Q' ? (unsigned long long) v.i : sp.len == 'l' ? (unsigned long) v.i
                           : sp.len == 'h' ? (unsigned short) v.i
                      : sp.len == 'H' ? (unsigned char) v.i : (unsigned int) v.i;
      __fmtnum(put, ctx, u, c == 'u' ? 10 : c == 'o' ? 8 : 16, 0, prec, width, fl & ~(c == 'u' ? FfAlt : 0), c == 'X'); }
    else if (c == 'f' || c == 'F' || c == 'e' || c == 'E' || c == 'g' || c == 'G' || c == 'a' || c == 'A') {
#if __LDBL_MANT_DIG__ == 113 || __LDBL_MANT_DIG__ == 64
      if (sp.len == 'L') __fmtldbl(put, ctx, v.q, c, prec, width, fl); else
#endif
      __fmtflo(put, ctx, v.d, c, prec, width, fl); }
    else if (c == 'p') {                     /* glibc's: 0x and the hex, or (nil) */
      if (v.i) __fmtnum(put, ctx, (unsigned long) v.i, 16, 0, prec, width, fl | FfAlt, 0);
      else { int pad = width > 5 ? width - 5 : 0;
             if (!(fl & FfLeft)) __pad(put, ctx, pad, 32);
             for (char const *q = "(nil)"; *q; q++) put(ctx, *q);
             if (fl & FfLeft) __pad(put, ctx, pad, 32); } }
    else if (c == 'n') {
      void *p = (void *) (long) v.i;
      if (sp.len == 'H') *(signed char *) p = (signed char) k.n;
      else if (sp.len == 'h') *(short *) p = (short) k.n;
      else if (sp.len == 'Q') *(long long *) p = k.n;
      else if (sp.len == 'l') *(long *) p = k.n;
      else *(int *) p = (int) k.n; }
    else for (; at <= fmt; at++) put(ctx, *at); }   /* not a conversion: the text stands */
  va_end(A.ap);
  if (k.bad) { errno = EILSEQ; return -1; }
  return (int) k.n; }
int fprintf(FILE *f, char const *fmt, ...) {
  va_list ap; va_start(ap, fmt);
  int r = __fmt(__femit, f, fmt, ap);
  va_end(ap);
  return r; }
int snprintf(char *p, size_t n, char const *fmt, ...) {
  struct __sctx s;
  s.p = p; s.n = n; s.at = 0;
  va_list ap; va_start(ap, fmt);
  int r = __fmt(__semit, &s, fmt, ap);
  va_end(ap);
  if (n) p[s.at < n ? s.at : n - 1] = 0;
  return r < 0 ? r : (int) s.at; }
int printf(char const *fmt, ...) {
  va_list ap; va_start(ap, fmt);
  int r = __fmt(__femit, stdout, fmt, ap);
  va_end(ap);
  return r; }
/* __fmt copies the va_list it is handed, so the v-variants just forward it */
int vfprintf(FILE *f, char const *fmt, va_list ap) { return __fmt(__femit, f, fmt, ap); }
int vprintf(char const *fmt, va_list ap) { return __fmt(__femit, stdout, fmt, ap); }
int vsnprintf(char *p, size_t n, char const *fmt, va_list ap) {
  struct __sctx s; s.p = p; s.n = n; s.at = 0;
  int r = __fmt(__semit, &s, fmt, ap);
  if (n) p[s.at < n ? s.at : n - 1] = 0;
  return r < 0 ? r : (int) s.at; }
/* measure with a null sink, then format into a fresh block */
int vasprintf(char **out, char const *fmt, va_list ap) {
  struct __sctx s; s.p = 0; s.n = 0; s.at = 0;
  va_list m;                                       /* a copy: __fmt walks the list to its end */
  va_copy(m, ap);
  int r = __fmt(__semit, &s, fmt, m);
  va_end(m);
  if (r < 0) return *out = 0, -1;
  char *b = malloc(s.at + 1);
  if (!b) return *out = 0, -1;
  struct __sctx t; t.p = b; t.n = s.at + 1; t.at = 0;
  __fmt(__semit, &t, fmt, ap);
  b[t.at] = 0;
  return *out = b, (int) t.at; }

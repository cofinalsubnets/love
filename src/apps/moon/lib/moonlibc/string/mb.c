#include "../impl.h"
#include <wchar.h>
#include <uchar.h>

/* the C locale is ascii only (past 0x7f is EILSEQ, as glibc); a UTF-8 LC_CTYPE reads up to six
 * bytes, no overlong, no surrogate. mbstate_t holds length << 4 | bytes owed, and the bits so far */
static int ill(void) { errno = EILSEQ; return -1; }

wint_t btowc(int c) { return c >= 0 && c < 128 ? (wint_t) c : WEOF; }
int wctob(wint_t w) { return w < 128 ? (int) w : EOF; }
int mbsinit(mbstate_t const *ps) { return !ps || !ps->count; }

/* the decoder under mbrtowc and mbrtoc16/32: the code point in *pv, whatever wchar_t's width */
static size_t dec(unsigned *pv, char const *s, size_t n, mbstate_t *ps) {
  *pv = 0;
  if (!s) { ps->count = 0; return 0; }
  if (!n) return (size_t) -2;
  unsigned len = (unsigned) ps->count >> 4, owe = (unsigned) ps->count & 15, v = ps->value;
  size_t k = 0;
  if (!owe) {
    unsigned c = (unsigned char) s[k++];
    if (c < 128) { *pv = c; return c ? 1 : 0; }
    if (!__love_utf8 || !(len = __mblead(c, &v))) return (size_t) ill();
    owe = len - 1; }
  for (; owe && k < n; k++, owe--) {
    unsigned c = (unsigned char) s[k];
    if (!__mbtail(len, owe, v, c)) { ps->count = 0; return (size_t) ill(); }
    v = v << 6 | (c & 0x3f); }
  if (owe) { ps->count = (int) (len << 4 | owe); ps->value = v; return (size_t) -2; }
  ps->count = 0;
  *pv = v;
  return k; }
size_t mbrtowc(wchar_t *pw, char const *s, size_t n, mbstate_t *ps) {
  static mbstate_t own;
  unsigned v;
  size_t r = dec(&v, s, n, ps ? ps : &own);
  if (r < (size_t) -2 && pw) *pw = (wchar_t) v;
  return r; }
size_t mbrlen(char const *s, size_t n, mbstate_t *ps) { return mbrtowc(0, s, n, ps); }

/* the encoder under wcrtomb and c16/32rtomb: u to s, the length or (size_t) -1 */
static size_t enc(char *s, unsigned u) {
  if (u < 128) { *s = (char) u; return 1; }
  if (!__love_utf8 || u > 0x7fffffffu || (u >= 0xd800 && u < 0xe000)) return (size_t) ill();
  unsigned n = u < 0x800 ? 2 : u < 0x10000 ? 3 : u < 0x200000 ? 4 : u < 0x4000000 ? 5 : 6;
  s[0] = (char) ((0xff00u >> n & 0xff) | u >> 6 * (n - 1));
  for (unsigned i = 1; i < n; i++) s[i] = (char) (0x80 | (u >> 6 * (n - 1 - i) & 0x3f));
  return n; }
/* unsigned: wchar_t's sign is the abi's, and past 0x7fffffff is no character on either */
size_t wcrtomb(char *s, wchar_t w, mbstate_t *ps) { (void) ps; return s ? enc(s, (unsigned) w) : 1; }

/* uchar.h's: utf-32 and utf-16 code units, past 0x10ffff no character. a state of count -1 owes
 * mbrtoc16's low surrogate, -2 holds c16rtomb's high one, in value */
size_t mbrtoc32(char32_t *pc, char const *s, size_t n, mbstate_t *ps) {
  static mbstate_t own;
  if (!ps) ps = &own;
  unsigned v;
  size_t r = dec(&v, s, n, ps);
  if (r >= (size_t) -2) return r;
  if (v > 0x10ffff) return (size_t) ill();
  if (pc) *pc = v;
  return r; }
size_t c32rtomb(char *s, char32_t c, mbstate_t *ps) {
  (void) ps;
  if (!s) return 1;
  if (c > 0x10ffff) return (size_t) ill();
  return enc(s, c); }
size_t mbrtoc16(char16_t *pc, char const *s, size_t n, mbstate_t *ps) {
  static mbstate_t own;
  if (!ps) ps = &own;
  if (ps->count == -1) {
    if (pc) *pc = (char16_t) ps->value;
    ps->count = 0; ps->value = 0;
    return (size_t) -3; }
  char32_t v;
  size_t r = mbrtoc32(&v, s, n, ps);
  if (r >= (size_t) -2) return r;
  if (v > 0xffff) {
    if (pc) *pc = (char16_t) (0xd800 + ((v - 0x10000) >> 10));
    ps->count = -1; ps->value = 0xdc00 + (v & 0x3ff);
    return r; }
  if (pc) *pc = (char16_t) v;
  return r; }
size_t c16rtomb(char *s, char16_t c, mbstate_t *ps) {
  static mbstate_t own;
  if (!ps) ps = &own;
  if (!s) { ps->count = 0; return 1; }
  if (ps->count == -2) {
    unsigned hi = ps->value;
    ps->count = 0;
    if (c < 0xdc00 || c >= 0xe000) return (size_t) ill();
    return enc(s, 0x10000 + ((hi - 0xd800) << 10) + (c - 0xdc00u)); }
  if (c >= 0xd800 && c < 0xdc00) { ps->count = -2; ps->value = c; return 0; }
  if (c >= 0xdc00 && c < 0xe000) return (size_t) ill();
  return enc(s, c); }

int mbtowc(wchar_t *pw, char const *s, size_t n) {
  if (!s) return 0;
  mbstate_t st = {0};
  size_t r = mbrtowc(pw, s, n, &st);
  return r == (size_t) -2 ? ill() : (int) r; }
int mblen(char const *s, size_t n) { return mbtowc(0, s, n); }
int wctomb(char *s, wchar_t w) { return s ? (int) wcrtomb(s, w, 0) : 0; }

/* the string forms: to the nul or n written, (size_t) -1 at an unconvertible one */
size_t mbsrtowcs(wchar_t *d, char const **src, size_t n, mbstate_t *ps) {
  char const *s = *src;
  size_t k = 0;
  for (; !d || k < n; k++) {
    wchar_t w;
    size_t r = mbrtowc(&w, s, 6, ps);
    if (r == (size_t) -1) { if (d) *src = s; return r; }
    if (d) d[k] = w;
    if (!r) { if (d) *src = 0; return k; }
    s += r; }
  *src = s;
  return k; }
size_t wcsrtombs(char *d, wchar_t const **src, size_t n, mbstate_t *ps) {
  wchar_t const *s = *src;
  size_t k = 0;
  for (;; s++) {
    char b[6];
    size_t r = wcrtomb(b, *s, ps);
    if (r == (size_t) -1) { if (d) *src = s; return r; }
    if (d && k + r > n) break;
    if (d) memcpy(d + k, b, r);
    if (!*s) { if (d) *src = 0; return k; }
    k += r; }
  *src = s;
  return k; }
size_t mbstowcs(wchar_t *d, char const *s, size_t n) { return mbsrtowcs(d, &s, n, 0); }
size_t wcstombs(char *d, wchar_t const *s, size_t n) { return wcsrtombs(d, &s, n, 0); }
size_t wcslen(wchar_t const *s) { size_t n = 0; while (s[n]) n++; return n; }

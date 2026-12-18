/* <uchar.h> against glibc's: utf-8 to utf-32 and utf-16 code units and back, in the C locale
 * (ascii, a byte past 0x7f is EILSEQ) and in C.UTF-8. a four-byte character is a surrogate pair
 * in utf-16: mbrtoc16 owes the low half, answered by (size_t) -3; c16rtomb holds the high one.
 * glibc's C.UTF-8 takes 0x110000 and past, which utf-32 has not; a malformed one fails at the
 * byte where ours finds it, glibc's sometimes later: neither is read here */
#include <uchar.h>
#include <locale.h>
#include <string.h>
#include <errno.h>
#include "say.h"

static char const *const ins[] = { "a", "\xc3\xa9", "\xe2\x82\xac", "\xf0\x9f\x98\x80", "\xc0\x80",
                                   "\xed\xa0\x80", "\x80", "" };
static void bytes(char const *k, char const *s, long n) {
  say_n(k, n);
  for (long i = 0; i < n && n < 16; i++) say_n("  byte", (unsigned char) s[i]); }

static void run(void) {
  for (unsigned i = 0; i < sizeof ins / sizeof *ins; i++) {
    char const *s = ins[i]; size_t n = strlen(s) + 1;
    mbstate_t st; memset(&st, 0, sizeof st);
    char32_t c = 7; errno = 0;
    say_n("in", (long) i);
    size_t r = mbrtoc32(&c, s, n, &st);
    say_n("  mbrtoc32", (long) r); say_n("  c32", (long) c); say_n("  errno", errno);
    /* a good one a byte at a time: (size_t) -2 until the last */
    memset(&st, 0, sizeof st); errno = 0;
    for (size_t k = 0; r < (size_t) -2 && k + 1 < n; k++) say_n("  bytewise", (long) mbrtoc32(&c, s + k, 1, &st));
    memset(&st, 0, sizeof st); errno = 0;
    char16_t h = 7;
    say_n("  mbrtoc16", (long) mbrtoc16(&h, s, n, &st)); say_n("  c16", (long) h);
    say_n("  again", (long) mbrtoc16(&h, s, n, &st)); say_n("  c16", (long) h); say_n("  errno", errno); }
  char32_t const cs[] = { 'a', 0, 0xe9, 0x20ac, 0xffff, 0x1f600, 0x10ffff, 0xd800 };
  for (unsigned i = 0; i < sizeof cs / sizeof *cs; i++) {
    char b[8]; mbstate_t st; memset(&st, 0, sizeof st); errno = 0;
    say_n("c32", (long) cs[i]);
    size_t r = c32rtomb(b, cs[i], &st);
    bytes("  c32rtomb", b, (long) r); say_n("  errno", errno); }
  char16_t const hs[] = { 'z', 0x20ac, 0xd83d, 0xde00, 0xdc00, 0xd800, 'q' };
  mbstate_t st; memset(&st, 0, sizeof st);
  for (unsigned i = 0; i < sizeof hs / sizeof *hs; i++) {
    char b[8]; errno = 0;
    say_n("c16", (long) hs[i]);
    size_t r = c16rtomb(b, hs[i], &st);
    bytes("  c16rtomb", b, (long) r); say_n("  errno", errno); }
  say_n("c32rtomb null", (long) c32rtomb(0, 0x20ac, 0)); say_n("mbrtoc32 null", (long) mbrtoc32(0, 0, 0, 0)); }

int main(void) {
  say_n("char16_t", (long) sizeof (char16_t)); say_n("char32_t", (long) sizeof (char32_t));
  s_put("-- C\n"); run();
  say_n("C.UTF-8", setlocale(LC_CTYPE, "C.UTF-8") != 0);
  s_put("-- C.UTF-8\n"); run();
  return 0; }

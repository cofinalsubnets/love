#define _GNU_SOURCE
/* the wide strings: each of wchar.h's string and memory forms over the same few texts, their
 * answers as text, a sign or an offset; the C locale's columns over the first 256 characters */
#include <stdlib.h>
#include <string.h>
#include <wchar.h>
#include "say.h"

/* a wide text as ascii, for the frame: a character past it shows as ? */
static void say_w(char const *k, wchar_t const *w) {
  char b[128];
  int i = 0;
  if (!w) { say_n(k, -1); return; }
  for (; w[i] && i < 127; i++) b[i] = w[i] > 0 && w[i] < 128 ? (char) w[i] : '?';
  b[i] = 0;
  say_s(k, b); }
static long sgn(long v) { return v < 0 ? -1 : v > 0; }
static long off(wchar_t const *p, wchar_t const *b) { return p ? (long) (p - b) : -1; }

int main(void) {
  wchar_t const *h = L"the quick brown fox";
  wchar_t b[64], c[64];
  say_n("wcschr o", off(wcschr(h, L'o'), h));
  say_n("wcschr nul", off(wcschr(h, 0), h));
  say_n("wcschr z", off(wcschr(h, L'z'), h));
  say_n("wcsrchr o", off(wcsrchr(h, L'o'), h));
  say_n("wcsrchr nul", off(wcsrchr(h, 0), h));
  say_n("wcsspn", (long) wcsspn(h, L"eht "));
  say_n("wcscspn", (long) wcscspn(h, L"qk"));
  say_n("wcspbrk", off(wcspbrk(h, L"wx"), h));
  say_n("wcspbrk none", off(wcspbrk(h, L"Z"), h));
  say_n("wcsnlen 5", (long) wcsnlen(h, 5));
  say_n("wcsnlen 99", (long) wcsnlen(h, 99));
  say_n("wcsncmp 4", sgn(wcsncmp(L"thee", L"them", 3)));
  say_n("wcsncmp lt", sgn(wcsncmp(L"thee", L"them", 4)));
  say_n("wcsncmp 0", sgn(wcsncmp(L"a", L"b", 0)));
  say_n("wcscoll", sgn(wcscoll(L"abc", L"abd")));
  say_n("wmemcmp", sgn(wmemcmp(L"abcd", L"abce", 4)));
  say_n("wmemcmp 3", sgn(wmemcmp(L"abcd", L"abce", 3)));
  say_w("wcscpy", wcscpy(b, h));
  say_w("wcscat", wcscat(b, L" jumps"));
  say_w("wcsncat", wcsncat(b, L" over the dog", 9));
  wmemset(c, L'#', 10);
  say_w("wcsncpy", (wcsncpy(c, L"ab", 6), c[6] = 0, c));
  say_n("wcsncpy pad", c[3] == 0 && c[5] == 0);
  wcsncpy(c, L"abcdef", 3), c[3] = 0;
  say_w("wcsncpy cut", c);
  say_n("wcsxfrm", (long) wcsxfrm(c, L"xyz", 8));
  say_w("wcsxfrm out", c);
  say_n("wcsxfrm short", (long) wcsxfrm(NULL, L"xyz", 0));
  wchar_t *d = wcsdup(h);
  say_w("wcsdup", d);
  say_n("wcsdup apart", d != h);
  free(d);
  wcscpy(b, L"  one, two,,three ");
  wchar_t *st, *t = wcstok(b, L" ,", &st);
  while (t) say_w("wcstok", t), t = wcstok(NULL, L" ,", &st);
  say_n("wmemchr", off(wmemchr(h, L'q', 19), h));
  say_n("wmemchr past", off(wmemchr(h, L'x', 10), h));
  wcscpy(b, L"0123456789");
  wmemmove(b + 2, b, 5);
  say_w("wmemmove up", b);
  wmemmove(b, b + 3, 5);
  say_w("wmemmove down", b);
  say_w("wmemcpy", (wmemcpy(c, L"copy", 5), c));
  long w = 0;
  for (wchar_t k = 0; k < 256; k++) w = w * 3 % 1000003 + wcwidth(k) + 1;
  say_n("wcwidth 0..255", w);
  say_n("wcwidth a", wcwidth(L'a'));
  say_n("wcwidth tab", wcwidth(L'\t'));
  say_n("wcwidth nul", wcwidth(0));
  say_n("wcswidth", wcswidth(L"hello", 9));
  say_n("wcswidth 3", wcswidth(L"hello", 3));
  say_n("wcswidth ctl", wcswidth(L"a\tb", 3));
  return 0; }

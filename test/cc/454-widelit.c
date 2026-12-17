/* a wide string literal is a static object (C11 6.4.5p6), as a plain one is: a pointer to it
 * outlives the function that named it, and equal ones may share. an array it initializes is
 * the array's own copy, fresh at each entry. bits name the failing check, 0 passes */
#include <stddef.h>
typedef unsigned short char16_t;
typedef unsigned int char32_t;
struct m { int k; wchar_t w[4]; };
const wchar_t *gp = L"glob";
wchar_t ga[] = L"arr";
__attribute__((noinline)) const wchar_t *wl(void) { return L"wide"; }
__attribute__((noinline)) const char16_t *ul(void) { return u"utf16\U0001F600"; }
__attribute__((noinline)) const char32_t *Ul(void) { return U"utf32"; }
__attribute__((noinline)) const wchar_t *pick(int k) { return k ? L"yes" : L"no"; }
static inline const wchar_t *inl(void) { return L"inl"; }
__attribute__((noinline)) const wchar_t *viainl(void) { return inl(); }
__attribute__((noinline)) int clob(int n)
{
  volatile long a[512];
  for (int i = 0; i < 512; i++) a[i] = -1 - i * n;
  return (int)a[n & 511];
}
__attribute__((noinline)) int fresh(void)
{
  int bad = 0;
  for (int i = 0; i < 3; i++) {
    wchar_t a[] = L"abc";
    struct m s = { i, L"xy" };
    bad |= a[0] != L'a' || s.w[1] != L'y' || s.w[2] != 0 || s.k != i;
    a[0] = L'z'; s.w[1] = L'q';
  }
  return bad;
}
int main(void)
{
  const wchar_t *a = wl(), *e = pick(1), *f = pick(0), *g = viainl();
  const char16_t *b = ul();
  const char32_t *c = Ul();
  clob(3); clob(5);
  int r = 0;
  r |= !(a[0] == L'w' && a[3] == L'e' && !a[4]) << 0;
  r |= !(b[0] == u'u' && b[4] == u'6' && b[5] == 0xd83d && b[6] == 0xde00 && !b[7]) << 1;
  r |= !(c[0] == U'u' && c[4] == U'2' && !c[5]) << 2;
  r |= !(e[0] == L'y' && !e[3] && f[0] == L'n' && !f[2]) << 3;
  r |= !(g[0] == L'i' && g[2] == L'l' && !g[3]) << 4;
  r |= (wl() != wl()) << 5;
  r |= fresh() << 6;
  r |= (sizeof L"ab" != 3 * sizeof(wchar_t) || sizeof u"ab" != 6 || sizeof U"ab" != 12) << 7;
  r |= !(gp[0] == L'g' && !gp[4] && ga[2] == L'r' && sizeof ga == 4 * sizeof(wchar_t)) << 8;
  r |= _Generic(L"x", wchar_t *: 0, default: 1) << 9;
  r |= ((unsigned long)a % _Alignof(wchar_t) || (unsigned long)c % _Alignof(char32_t)) << 10;
  return r;
}

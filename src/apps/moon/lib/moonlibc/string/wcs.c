#include "../impl.h"
#include <wchar.h>

/* wchar_t compares as its own type, signed here as in glibc */
int wcscmp(wchar_t const *a, wchar_t const *b) {
  while (*a && *a == *b) a++, b++;
  return *a < *b ? -1 : *a > *b; }
wchar_t *wcsstr(wchar_t const *h, wchar_t const *n) {
  if (!*n) return (wchar_t *) h;
  for (; *h; h++) {
    size_t i = 0;
    while (n[i] && h[i] == n[i]) i++;
    if (!n[i]) return (wchar_t *) h; }
  return 0; }
int wcsncmp(wchar_t const *a, wchar_t const *b, size_t n) {
  for (; n && *a && *a == *b; n--) a++, b++;
  return !n ? 0 : *a < *b ? -1 : *a > *b; }
int wcscoll(wchar_t const *a, wchar_t const *b) { return wcscmp(a, b); }   /* the c locale's order */
size_t wcsxfrm(wchar_t *d, wchar_t const *s, size_t n) {
  size_t k = wcslen(s);
  if (k < n) wmemcpy(d, s, k + 1);
  return k; }
int wmemcmp(wchar_t const *a, wchar_t const *b, size_t n) {
  for (; n; n--, a++, b++) if (*a != *b) return *a < *b ? -1 : 1;
  return 0; }
wchar_t *wcschr(wchar_t const *s, wchar_t c) {
  for (;; s++) { if (*s == c) return (wchar_t *) s; if (!*s) return 0; } }
wchar_t *wcsrchr(wchar_t const *s, wchar_t c) {
  wchar_t const *r = 0;
  for (;; s++) { if (*s == c) r = s; if (!*s) return (wchar_t *) r; } }
size_t wcsspn(wchar_t const *s, wchar_t const *a) {
  size_t k = 0;
  while (s[k] && wcschr(a, s[k])) k++;
  return k; }
size_t wcscspn(wchar_t const *s, wchar_t const *a) {
  size_t k = 0;
  while (s[k] && !wcschr(a, s[k])) k++;
  return k; }
wchar_t *wcspbrk(wchar_t const *s, wchar_t const *a) {
  s += wcscspn(s, a);
  return *s ? (wchar_t *) s : 0; }
wchar_t *wcscpy(wchar_t *d, wchar_t const *s) { return wmemcpy(d, s, wcslen(s) + 1); }
wchar_t *wcsncpy(wchar_t *d, wchar_t const *s, size_t n) {
  size_t k = wcsnlen(s, n);
  wmemcpy(d, s, k);
  return wmemset(d + k, 0, n - k), d; }
wchar_t *wcscat(wchar_t *d, wchar_t const *s) { return wcscpy(d + wcslen(d), s), d; }
wchar_t *wcsncat(wchar_t *d, wchar_t const *s, size_t n) {
  wchar_t *e = d + wcslen(d);
  size_t k = wcsnlen(s, n);
  wmemcpy(e, s, k), e[k] = 0;
  return d; }
wchar_t *wcstok(wchar_t *s, wchar_t const *a, wchar_t **p) {
  if (!s) s = *p;
  s += wcsspn(s, a);
  if (!*s) return *p = s, (wchar_t *) 0;
  wchar_t *e = s + wcscspn(s, a);
  if (*e) *e++ = 0;
  return *p = e, s; }
size_t wcsnlen(wchar_t const *s, size_t n) {
  size_t k = 0;
  while (k < n && s[k]) k++;
  return k; }
wchar_t *wcsdup(wchar_t const *s) {
  size_t k = wcslen(s) + 1;
  wchar_t *d = malloc(k * sizeof *d);
  return d ? wmemcpy(d, s, k) : 0; }
wchar_t *wmemchr(wchar_t const *s, wchar_t c, size_t n) {
  for (; n; n--, s++) if (*s == c) return (wchar_t *) s;
  return 0; }
wchar_t *wmemcpy(wchar_t *d, wchar_t const *s, size_t n) { return memcpy(d, s, n * sizeof *s); }
wchar_t *wmemmove(wchar_t *d, wchar_t const *s, size_t n) { return memmove(d, s, n * sizeof *s); }
wchar_t *wmemset(wchar_t *d, wchar_t c, size_t n) {
  for (size_t i = 0; i < n; i++) d[i] = c;
  return d; }
int wcwidth(wchar_t c) { return !c ? 0 : c >= 32 && c < 127 ? 1 : -1; }
int wcswidth(wchar_t const *s, size_t n) {
  int w = 0;
  for (; n && *s; n--, s++) {
    int k = wcwidth(*s);
    if (k < 0) return -1;
    w += k; }
  return w; }

/* a bare target's floor under qemu's linux user mode: _start, the copies a compiler calls, and a
   printf for report.c and lay.c alone (%d %ld %s %c, %llx with a width and 0). xtensa's syscalls */
#include <stdarg.h>
int main(void);
static void sysx(int n, int a, const void *b, int c) {
  /* the number in a2 (holo's r0), the arguments a6 a3 a4 (r4 r1 r2); a6 kept in a11 (r8) */
  __attribute__((holo)) asm volatile("mov r8, r4\n\tmov r4, %1\n\tmov r1, %2\n\tmov r2, %3\n\tmov r0, %0\n\tsys\n\tmov r4, r8"
    :: "r"(n), "r"(a), "r"(b), "r"(c) : "r0", "r1", "r2", "r8", "memory");
}
void _start(void) { sysx(119, main(), 0, 0); for (;;); }
void *memset(void *p, int c, unsigned long n) { unsigned char *q = p; while (n--) *q++ = (unsigned char)c; return p; }
void *memcpy(void *a, const void *b, unsigned long n) {
  unsigned char *x = a; const unsigned char *y = b; while (n--) *x++ = *y++; return a;
}
void *memmove(void *a, const void *b, unsigned long n) {
  unsigned char *x = a; const unsigned char *y = b;
  if (x < y) { while (n--) *x++ = *y++; } else { x += n; y += n; while (n--) *--x = *--y; }
  return a;
}
static char buf[256];
static int nb;
static void put(int c) { buf[nb++] = (char)c; if (nb == (int)sizeof buf || c == '\n') { sysx(13, 1, buf, nb); nb = 0; } }
static void num(unsigned long long v, int base, int w, int z) {
  char d[24]; int i = 0;
  do { d[i++] = "0123456789abcdef"[v % base]; v /= base; } while (v);
  while (i < w--) put(z ? '0' : ' ');
  while (i) put(d[--i]);
}
int printf(const char *f, ...) {
  va_list ap; va_start(ap, f);
  for (; *f; f++) {
    if (*f != '%') { put(*f); continue; }
    int z = 0, w = 0, l = 0;
    if (*++f == '0') z = 1, f++;
    while (*f >= '0' && *f <= '9') w = w * 10 + *f++ - '0';
    while (*f == 'l') l++, f++;
    switch (*f) {
      case 'd': { long long v = l > 1 ? va_arg(ap, long long) : l ? va_arg(ap, long) : va_arg(ap, int);
                  if (v < 0) put('-'), v = -v; num(v, 10, w, z); break; }
      case 'x': num(l > 1 ? va_arg(ap, unsigned long long) : va_arg(ap, unsigned), 16, w, z); break;
      case 's': for (const char *s = va_arg(ap, const char *); *s; s++) put(*s); break;
      case 'c': put(va_arg(ap, int)); break;
      default: put(*f);
    }
  }
  va_end(ap);
  if (nb) sysx(13, 1, buf, nb), nb = 0;
  return 0;
}

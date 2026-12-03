/* va_arg of an __int128: an even register pair, past the registers, after an odd count */
typedef unsigned __int128 u;
#define W(h, l) (((u)(h##ULL) << 64) | l##ULL)
/* each check that misses adds 1 to the exit code */
static int bad;
static void ck(u got, u want) { bad += got != want; }
__attribute__((noinline)) u sum(int n, ...) {
  __builtin_va_list ap; __builtin_va_start(ap, n); u s = 0;
  for (int i = 0; i < n; i++) s = s * 3 + __builtin_va_arg(ap, u);
  __builtin_va_end(ap); return s;
}
/* a word between wide values leaves a register's gap or the stack's alignment to skip */
__attribute__((noinline)) u mix(int n, ...) {
  __builtin_va_list ap; __builtin_va_start(ap, n); u s = 0;
  for (int i = 0; i < n; i++) { long k = __builtin_va_arg(ap, long); u w = __builtin_va_arg(ap, u); s = s * 5 + w + k; }
  __builtin_va_end(ap); return s;
}
int main(void) {
  u a = ((u)0x0123456789abcdefULL << 64) | 0xfedcba9876543210ULL, b = ((u)7 << 100) + 5, c = ~(u)0;
  ck(sum(1, a), W(0x0123456789abcdef, 0xfedcba9876543210));
  ck(sum(3, a, b, c), W(0x0a3d71f3d70a3d6f, 0xf5c28f5c28f5c29e));
  ck(sum(6, a, b, c, a, b, c), W(0x1eb876ab851eb83e, 0xe147ae147ae14948));
  ck(mix(1, 3L, a), W(0x0123456789abcdef, 0xfedcba9876543213));
  ck(mix(4, 1L, a, 2L, b, 3L, c, 4L, a), W(0x8f5c33e5c28f5c1f, 0x70a3d70a3d70a51a));
  return bad;
}

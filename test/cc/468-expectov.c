/* __builtin_expect's hint runs for its effects, and the overflow builtins into a 128-bit
   result: the magnitudes meet exactly, only *r's range can refuse them */
static int z;
__attribute__((noinline)) static int hint(int c) { return __builtin_expect(c, z++) ? 7 : z; }

int main(void)
{
  int r = 0;
  r += hint(1) == 7 && z == 1;
  r += hint(0) == 2;
#ifdef __SIZEOF_INT128__
  unsigned __int128 u; __int128 s;
  r += !__builtin_mul_overflow(-1, 1, &s) && s == -1;
  r += __builtin_mul_overflow(-1, 1, &u) && u == (unsigned __int128) -1;
  r += !__builtin_mul_overflow(0xffffffffffffffffull, 0xffffffffffffffffull, &u)
       && u == (unsigned __int128) 0xffffffffffffffffull * 0xffffffffffffffffull;
  r += __builtin_mul_overflow(0xffffffffffffffffull, 0xffffffffffffffffull, &s);
  r += !__builtin_mul_overflow(-9223372036854775807LL - 1, -9223372036854775807LL - 1, &s)
       && s == (__int128) 1 << 126;
  r += !__builtin_add_overflow(0xffffffffffffffffull, 1, &u) && u == (unsigned __int128) 1 << 64;
  r += __builtin_sub_overflow(0, 1, &u);
  r += !__builtin_mul_overflow((unsigned char) 4, -16, &u) == 0 && u == (unsigned __int128) -64;
#else
  r += 8;
#endif
  return r;                              /* 10 */
}

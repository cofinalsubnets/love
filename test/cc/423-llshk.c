/* a long long shifted by a literal count: whole words, a word and a bit, and bits alone,
 * each way and signed, folded and not. main answers a bit a reading, held to gcc */

typedef long long ll;
typedef unsigned long long ull;
volatile ll a = 0x123456789abcdef0LL, b = -0x123456789abcdefLL;
volatile ull c = 0xfedcba9876543210ULL;

int main(void) {
  int r = 0;
  r |= ((0x100000000 >> 32) == 1) << 0;
  r |= ((a >> 16) == 0x123456789abcLL) << 1;
  r |= ((b >> 32) == -0x1234568LL) << 2;
  r |= ((c >> 48) == 0xfedcULL && (c >> 17) == 0x7f6e5d4c3b2aULL) << 3;
  r |= ((a << 16) == 0x56789abcdef00000LL && (a << 33) == 0x3579bde000000000LL) << 4;
  r |= ((b >> 60) == -1 && (b >> 1) == -0x91a2b3c4d5e6f8LL) << 5;
  r |= ((c << 32) == 0x7654321000000000ULL && (c >> 64 - 1) == 1) << 6;
  r |= ((ull)b >> 63 == 1) << 7;
  return r; }

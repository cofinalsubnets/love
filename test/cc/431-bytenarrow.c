/* bytes worked as bytes: sums and masks that wrap, compares of widened chars against each
   other and against ints and literals either side of 128, a char counter, a char answer */
#include <stdint.h>

static volatile uint8_t vu[6] = {0, 1, 127, 128, 200, 255};
static volatile int8_t vs[6] = {0, 1, 127, -128, -56, -1};
static volatile int vi[3] = {-1, 255, 300};
static volatile uint8_t port;
static uint16_t h;

static void mix(uint16_t x) { h = (uint16_t) ((h ^ x) * 31u + (x >> 9)); }

__attribute__((noinline)) static uint8_t addu(uint8_t a, uint8_t b) { return a + b; }
__attribute__((noinline)) static uint8_t subu(uint8_t a, uint8_t b) { return b - a; }
__attribute__((noinline)) static int8_t negs(int8_t a) { return -a; }
__attribute__((noinline)) static uint8_t pack(uint8_t a, uint8_t b) { return (a & 0x0f) | (b << 4); }
__attribute__((noinline)) static uint8_t mulu(uint8_t a, uint8_t b) { return a * b * 3; }
__attribute__((noinline)) static uint8_t notu(uint8_t a) { return ~a ^ 0x5a; }
__attribute__((noinline)) static _Bool lt(uint8_t a, uint8_t b) { return a < b; }
__attribute__((noinline)) static int ltsx(int8_t a, int8_t b) { return (a < b) + 2 * (a <= b) + 4 * (a > -3); }
__attribute__((noinline)) static int ltmix(uint8_t a, int8_t b, int c) { return (a < b) + 2 * (a > c) + 4 * (b < c) + 8 * (a == 200); }

__attribute__((noinline)) static int hib(uint16_t a, uint16_t b) { return ((a ^ b) & 0x8000) ? 1 : 2; }

__attribute__((noinline)) static uint8_t sum(const volatile uint8_t *p, uint8_t n) {
  uint8_t s = 0;
  while (n--) s += *p++;
  return s;
}

__attribute__((noinline)) static unsigned count(uint8_t n) {
  unsigned k = 0;
  for (uint8_t i = 0; i < n; i++) { port = i; k += i; }
  for (uint8_t i = n; i != 0; i -= 3) { k ^= i; if (i < 3) break; }
  return k;
}

int main(void) {
  for (int i = 0; i < 6; i++)
    for (int j = 0; j < 6; j++) {
      uint8_t a = vu[i], b = vu[j];
      int8_t c = vs[i], d = vs[j];
      mix(addu(a, b)); mix(subu(a, b)); mix(pack(a, b)); mix(mulu(a, b)); mix(notu(a));
      mix(lt(a, b)); mix(ltsx(c, d)); mix(negs(c)); mix(ltmix(a, d, vi[j % 3]));
      mix(hib((uint16_t) ((uint16_t) a << 8 | c), (uint16_t) ((uint16_t) b << 8 | j)));
      mix((uint8_t) (a + 100) < b); mix((int8_t) (c - d) < 0); mix(a + b);
    }
  mix(sum(vu, 6)); mix(count(vu[4])); mix(count(vu[5])); mix(count(vu[2]));
  return (h ^ h >> 8) & 255;
}

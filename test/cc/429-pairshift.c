/* a 32-bit value shifted by every constant count, each way, folded to one byte */
#include <stdint.h>

static volatile uint32_t vu = 0x9e3779b9u;
static volatile int32_t vs = -0x12345679;
static uint32_t h;

static void mix(uint32_t x) { h = (h ^ x) * 31u + (x >> 16); }

#define K(k) mix(u << k); mix(u >> k); mix((uint32_t) (s >> k)); mix((uint32_t) (s << k));

int main(void) {
  uint32_t u = vu;
  int32_t s = vs;
  K(0) K(1) K(2) K(3) K(4) K(5) K(6) K(7) K(8) K(9) K(10) K(11) K(12) K(13) K(14) K(15)
  K(16) K(17) K(18) K(19) K(20) K(21) K(22) K(23) K(24) K(25) K(26) K(27) K(28) K(29) K(30) K(31)
  return (int) ((h ^ h >> 8 ^ h >> 16 ^ h >> 24) & 255);
}

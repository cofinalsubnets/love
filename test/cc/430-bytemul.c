/* 16-bit products with a byte side: a widened unsigned char, a literal in -256..255, or both */
#include <stdint.h>

static volatile uint16_t vw[4] = {0xbeef, 0x00ff, 0x8001, 0x7fff};
static volatile uint8_t vb[4] = {0xff, 0x81, 0x7f, 0x02};
static uint16_t h;

static void mix(uint16_t x) { h = (uint16_t) ((h ^ x) * 31u + (x >> 9)); }

static uint16_t wb(uint16_t w, uint8_t b) { return (uint16_t) (w * b); }
static uint16_t bw(uint8_t b, uint16_t w) { return (uint16_t) (b * w); }
static uint16_t bb(uint8_t a, uint8_t b) { return (uint16_t) ((unsigned) a * b); }
static uint16_t sq(uint8_t a) { return (uint16_t) ((unsigned) a * a); }
static uint16_t bl(uint8_t a, uint8_t b) { return (uint16_t) ((a & 127) * (b & 127)); }

int main(void) {
  for (int i = 0; i < 4; i++) {
    uint16_t w = vw[i];
    uint8_t b = vb[i], c = vb[3 - i];
    mix(wb(w, b)); mix(bw(b, w)); mix(bb(b, c)); mix(sq(b)); mix(bl(b, c));
    mix((uint16_t) (w * 0u)); mix((uint16_t) (w * 1u)); mix((uint16_t) (w * 255u));
    mix((uint16_t) (w * 128u)); mix((uint16_t) (w * 10u)); mix((uint16_t) (w * 0xff00u));
    mix((uint16_t) (w * 0xffffu)); mix((uint16_t) (w * 0xfffdu)); mix((uint16_t) (w * 0xff7fu));
    mix((uint16_t) (b * 200u)); mix((uint16_t) (c * 0xfff0u));
  }
  return (h ^ h >> 8) & 255;
}

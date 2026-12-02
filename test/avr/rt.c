/* avr's runtime held to a host's: one program over the helpers and crt0's memory (.data, .bss,
 * .rodata read through a pointer), its checksum sent out the uart on an avr and printed on a host
 * (-DHOST), as (b0 b1 b2 b3). no answer here leans on undefined or nan-signed behaviour */
#include <stdint.h>
#ifdef HOST
#include <stdio.h>
#endif

static uint32_t h = 7;
static int16_t zs[8];
static const char word[] = "runtime";
static volatile int32_t vs[] = {100000, -7, 997, -123456789, 65536, 3, -1, 2147483647};
static volatile uint32_t vu[] = {4000000000u, 7, 65535, 300000, 1, 0x80000000u, 12345, 99};
static volatile int16_t is[] = {-100, 7, 32767, -32768, 1, -1, 300, 13};
static volatile float vf[] = {1.5f, -0.1f, 3.0e10f, 1e-30f, 0.0f, -2.75f, 16777217.0f, 0.333333f};

static void mix(uint32_t v) { h = h * 31 + v; }
static uint32_t fbits(float f) { union { float f; uint32_t u; } x; x.f = f; return x.u; }

static void report(uint32_t v) {
#ifdef HOST
  printf("(%u %u %u %u)\n", (unsigned) (v & 255), (unsigned) (v >> 8 & 255), (unsigned) (v >> 16 & 255), (unsigned) (v >> 24));
#else
  *(volatile uint8_t *) 0xc1 = 8;                     /* the uno's transmitter on */
  for (int i = 0; i < 4; i++) *(volatile uint8_t *) 0xc6 = v >> (8 * i);
#endif
}

int main(void) {
  for (const char *p = word; *p; p++) mix((uint8_t) *p);
  for (int i = 0; i < 8; i++) zs[i] += i;
  for (int i = 0; i < 8; i++) {
    mix((uint32_t) zs[i]);
    for (int j = 0; j < 8; j++) {
      int32_t a = vs[i], b = vs[j];
      uint32_t ua = vu[i], ub = vu[j];
      int16_t x = is[i], y = is[j];
      uint16_t ux = (uint16_t) x, uy = (uint16_t) y;
      float f = vf[i], g = vf[j];
      mix((uint32_t) a * (uint32_t) b);
      if (b) { mix((uint32_t) (a / b)); mix((uint32_t) (a % b)); }
      if (ub) { mix(ua / ub); mix(ua % ub); }
      if (y && !(x == -32768 && y == -1)) { mix((uint32_t) (int32_t) (x / y)); mix((uint32_t) (int32_t) (x % y)); }
      if (uy) { mix(ux / uy); mix(ux % uy); }
      mix(ua >> (4 * j)); mix(ua << (4 * j + 1)); mix((uint32_t) (a >> (4 * j)));
      mix(fbits(f + g)); mix(fbits(f - g)); mix(fbits(f * g));
      if (g != 0) mix(fbits(f / g));
      mix((f < g) + 2 * (f <= g) + 4 * (f == g) + 8 * (f > g) + 16 * (f >= g) + 32 * (f != g));
      if (f > -2147483648.0f && f < 2147483648.0f) mix((uint32_t) (int32_t) f);
      if (f >= 0 && f < 4294967296.0f) mix((uint32_t) f);
      mix(fbits((float) a)); mix(fbits((float) ua));
    }
  }
  report(h);
  return 0;
}

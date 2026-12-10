/* an indexed address several loads and stores read: each answers as one access through it would */
#include <stdint.h>

static int8_t c8[8];
static int16_t s16[8];
static int32_t l32[8];
static uint64_t q64[8];
struct rec { int16_t a; int32_t b; uint8_t c; int64_t d; };
static struct rec rs[5];
static uint32_t h = 2166136261u;

__attribute__((noinline)) static void mix(uint64_t v) { for (int k = 0; k < 8; k++) { h ^= (uint8_t) (v >> 8 * k); h *= 16777619u; } }
__attribute__((noinline)) static int32_t rd32(const int32_t *p, unsigned i) { return p[i]; }
__attribute__((noinline)) static uint64_t rd64(unsigned i) { return q64[i & 7]; }
__attribute__((noinline)) static uint32_t lo64(unsigned i) { return (uint32_t) q64[i & 7]; }
__attribute__((noinline)) static void bump32(int32_t *p, unsigned i, int32_t k) { p[i] += k; }
__attribute__((noinline)) static void bump64(unsigned i, uint64_t k) { q64[i & 7] ^= k; q64[i & 7] += 1; }
__attribute__((noinline)) static void cp64(unsigned i, unsigned j) { q64[i & 7] = q64[j & 7]; }
__attribute__((noinline)) static int32_t near(unsigned i) { return l32[i] + l32[i + 1]; }
__attribute__((noinline)) static int16_t s2(unsigned i, int16_t v) { int16_t o = s16[i]; s16[i] = v; return o; }
__attribute__((noinline)) static int8_t c2(unsigned i) { c8[i] = (int8_t) (c8[i] * 3 + 1); return c8[i]; }
__attribute__((noinline)) static int64_t fields(unsigned i) {
  struct rec *r = &rs[i];
  r->a += 7; r->b ^= r->a; r->c = (uint8_t) (r->c + r->b); r->d -= r->c;
  return r->a + r->b + r->c + r->d; }
__attribute__((noinline)) static void across(int32_t *p, unsigned i) { int32_t v = p[i]; mix((uint64_t) v); p[i] = v * 5 - 1; }

int main(void) {
  for (int i = 0; i < 8; i++) {
    c8[i] = (int8_t) (i * 37 - 100); s16[i] = (int16_t) (i * 4099 - 15000);
    l32[i] = (int32_t) (i * 123456789u + 98765u); q64[i] = 0xfedcba9876543210ull * (uint64_t) (i + 1) + (uint64_t) i;
  }
  for (int i = 0; i < 5; i++) { rs[i].a = (int16_t) (i * 1000 - 2000); rs[i].b = i * -70000; rs[i].c = (uint8_t) (i * 51); rs[i].d = (int64_t) i * -12345678901ll; }
  for (unsigned r = 0; r < 3; r++)
    for (unsigned i = 0; i < 7; i++) {
      mix((uint64_t) rd32(l32, i)); mix(rd64(i + r)); mix(lo64(i * 3 + r));
      bump32(l32, i, (int32_t) (r * 1000003u)); bump64(i + r, 0x0123456789abcdefull >> r); cp64(i, i * 5 + r);
      mix((uint64_t) near(i)); mix((uint64_t) (uint16_t) s2(i, (int16_t) (i * 77 + r))); mix((uint64_t) (uint8_t) c2(i));
      mix((uint64_t) fields(i % 5)); across(l32, (i + r) & 7);
    }
  return (int) ((h ^ h >> 16) & 255);
}

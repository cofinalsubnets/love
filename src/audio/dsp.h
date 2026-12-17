// dsp.h -- what the dsp and codec nifs share: the transform (fft.c) and pcm_lay
#include <stdint.h>
// in place over n (a power of two) interleaved re im; tc ts: cos and sin of 2 pi k / n, k < n / 2.
// inv runs e^(+2 pi i jk / n), unscaled
void love_fft(wdouble *z, uintptr_t n, const wdouble *tc, const wdouble *ts, int inv);
// love_fft's halves: the bit-reversal, then the butterflies
void love_fft_rev(wdouble *z, uintptr_t n);
void love_fft_bf(wdouble *z, uintptr_t n, const wdouble *tc, const wdouble *ts, int inv);
// n samples scaled by v, laid as f32le (f) or s16le (clamped, rounded half away from zero) -> past the last
static love_inline uint8_t *pcm_lay(uint8_t *q, float const *x, uintptr_t n, bool f, double v) {
 for (uintptr_t i = 0; i < n; i++)
  if (f) { union { float f; uint32_t u; } c = {(float) (x[i] * v)}; for (int j = 0; j < 4; j++) *q++ = (uint8_t) (c.u >> (8 * j)); }
  else {
   double y = x[i] * v * 32768;
   y = y > 32767 ? 32767 : y < -32768 ? -32768 : y;
   int t = y >= 0 ? (int) (y + 0.5) : -(int) (-y + 0.5);
   *q++ = (uint8_t) t, *q++ = (uint8_t) (t >> 8); }
 return q; }

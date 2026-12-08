/* avr's interrupt handlers held to a host's checksum: timer1's compare A (a signal handler) and
 * compare B (an interrupt handler, A nesting in it) fire every few ten thousand cycles while main works
 * the helpers. A calls out, keeping every call-clobbered register; B calls nothing, keeping only what
 * it writes. a register a handler left changed moves main's checksum off the host's (-DHOST, no
 * interrupts); the fifth byte says every pass agreed */
#include <stdint.h>
#ifdef HOST
#include <stdio.h>
#else
#include "uart.h"
#endif

#define R8(a) (*(volatile uint8_t *) (a))

static volatile uint32_t junk = 12345;
static volatile uint16_t na, nb, tw;

__attribute__((noinline)) static void stir(void) {
  uint32_t a = junk;
  junk = a * 2654435761u + a / 7 + (a % 13) + (uint32_t) ((float) (a & 0xffff) * 1.5f);
}

#ifndef HOST
void __vector_11(void) __attribute__((signal));
void __vector_11(void) { na++; stir(); }
void __vector_12(void) __attribute__((interrupt));
void __vector_12(void) {
  uint16_t x = nb + 1;
  nb = x;
  x ^= x << 3;
  tw = x * 40503u + (x >> 5) + tw;
}
#endif

static uint32_t h;
static void mix(uint32_t v) { h = h * 31 + v; }

/* one pass over the helpers, the same answer every time it is let finish */
static uint32_t work(void) {
  uint32_t a = 1, b = 0x9e3779b9u;
  float f = 1.0f;
  h = 7;
  for (int16_t i = 1; i < 400; i++) {
    a = a * 1103515245u + 12345 + (uint32_t) i;
    b ^= a >> 3;
    int32_t q = (int32_t) a / (i | 1), r = (int32_t) b % (i * 3 + 1);
    f = f * 1.0001f + (float) (i & 15);
    mix(a + b + (uint32_t) q + (uint32_t) r + (uint32_t) (int32_t) f + (uint16_t) (i * 7) / (uint16_t) (i | 3));
  }
  return h;
}

static void report(uint32_t v, uint8_t ok) {
#ifdef HOST
  printf("(%u %u %u %u %u)\n", (unsigned) (v & 255), (unsigned) (v >> 8 & 255), (unsigned) (v >> 16 & 255), (unsigned) (v >> 24), (unsigned) ok);
#else
  uart_on();
  for (int i = 0; i < 4; i++) uart_put(v >> (8 * i));
  uart_put(ok);
#endif
}

/* passes run until each handler has fired 50 times, every one answering as the first */
int main(void) {
#ifdef HOST
  report(work(), 1);
#else
  R8(0x89) = 6000 >> 8; R8(0x88) = 6000 & 255;         /* OCR1A */
  R8(0x8b) = 2500 >> 8; R8(0x8a) = 2500 & 255;         /* OCR1B */
  R8(0x80) = 0; R8(0x81) = 0x0a;                      /* CTC on OCR1A, clk/8 */
  R8(0x6f) = 0x06;                                    /* OCIE1A and OCIE1B */
  __builtin_avr_sei();
  uint32_t first = work();
  uint8_t ok = 1;
  while (na < 50 || nb < 50) ok &= work() == first;
  __builtin_avr_cli();
  report(first, ok);
#endif
  return 0;
}

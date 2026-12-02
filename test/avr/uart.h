/* the 328p's usart0 at 115200 8n1 from a 16 mhz clock (u2x, ubrr 16), each byte sent once the data
 * register is empty. udre is read-only on the chip; writing it set lets a runner that reads back
 * what was written (test/holo/avrrun.l) see the register empty. qemu's uno ignores the rate */
#include <stdint.h>

#define UART8(a) (*(volatile uint8_t *) (a))

static void uart_on(void) {
  UART8(0xc5) = 0; UART8(0xc4) = 16;                  /* ubrr0 */
  UART8(0xc0) = 0x22;                                 /* u2x0, udre0 */
  UART8(0xc2) = 0x06;                                 /* 8n1 */
  UART8(0xc1) = 0x08;                                 /* the transmitter on */
}

static void uart_put(uint8_t b) {
  while (!(UART8(0xc0) & 0x20)) {}
  UART8(0xc6) = b;
}

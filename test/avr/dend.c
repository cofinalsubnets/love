/* a copied region whose bytes end short of .bss's alignment: crt0 copies flash up to __data_end__,
 * which must be the last byte the image carries, and clears .bss past it. the uart says the
 * table's sum (15) and the cleared word (0) */
#include <stdint.h>
#include "uart.h"

static const uint8_t t[117] = {1, 2, 3, [116] = 9};
volatile uint32_t z;

int main(void) {
  uint8_t s = 0;
  for (uint8_t i = 0; i < sizeof t; i++) s += t[i];
  uart_on();
  uart_put(s);
  uart_put(z);
  return 0;
}

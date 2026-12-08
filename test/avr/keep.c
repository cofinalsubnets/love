/* avr's wrapped helpers keep every register but their answers, as avr-gcc's callers assume: probe
 * fills r2..r31 with a pattern (Z the helper's address), calls the helper, and stores each register
 * back untouched. laid by clang, whose asm reaches any register, over mooncc's runtime. the uart
 * says how many helpers ran and how many registers one left changed, r1 not zero among them */
#include <stdint.h>
#include "uart.h"

/* each helper and the lowest register of its answer, which runs to r25 */
#define HS(X) X(__udivmodhi4, 22) X(__divmodhi4, 22) X(__udivmodsi4, 18) X(__divmodsi4, 18) X(__mulsi3, 22) \
  X(__umulhisi3, 22) X(__mulhisi3, 22) X(__usmulhisi3, 22) X(__muluhisi3, 22) X(__mulshisi3, 22) \
  X(__popcounthi2, 24) X(__parityhi2, 24) X(__clzhi2, 24) X(__ctzhi2, 24) X(__ffshi2, 24) \
  X(__popcountsi2, 24) X(__paritysi2, 24) X(__clzsi2, 24) X(__ctzsi2, 24) X(__ffssi2, 24) X(__bswapsi2, 22) \
  X(__popcountdi2, 24) X(__paritydi2, 24) X(__clzdi2, 24) X(__ctzdi2, 24) X(__ffsdi2, 24) X(__bswapdi2, 18) \
  X(__muldi3, 18) X(__udivdi3, 18) X(__divdi3, 18) X(__umoddi3, 18) X(__moddi3, 18) \
  X(__ashldi3, 18) X(__ashrdi3, 18) X(__lshrdi3, 18) \
  X(__floatdisf, 22) X(__floatundisf, 22) X(__fixsfdi, 18) X(__fixunssfdi, 18)
#define DECL(f, lo) void f(void);
HS(DECL)

volatile uint8_t after[32];
volatile uint16_t hp;
void probe(void);

/* the pattern 0x40 + n in rn, r16 carrying it to the low ones; r1 stays zero */
__asm__(
  ".global probe\n"
  "probe:\n"
  ".irp r,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,28,29\n push r\\r\n .endr\n"
  ".irp r,2,3,4,5,6,7,8,9,10,11,12,13,14,15\n ldi r16,0x40+\\r\n mov r\\r,r16\n .endr\n"
  ".irp r,16,17,18,19,20,21,22,23,24,25,26,27,28,29\n ldi r\\r,0x40+\\r\n .endr\n"
  " lds r30,hp\n lds r31,hp+1\n icall\n"
  ".irp r,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31\n sts after+\\r,r\\r\n .endr\n"
  " clr r1\n"
  ".irp r,29,28,17,16,15,14,13,12,11,10,9,8,7,6,5,4,3,2\n pop r\\r\n .endr\n"
  " ret\n");

static uint8_t n, bad;

static void check(void (*f)(void), uint8_t lo) {
  hp = (uint16_t) (uintptr_t) f;
  probe();
  n++;
  if (after[1]) bad++;
  for (uint8_t r = 2; r < 30; r++)
    if ((r < lo || 25 < r) && after[r] != 0x40 + r) bad++;
  if (after[30] != (uint8_t) hp || after[31] != hp >> 8) bad++;
}

int main(void) {
#define CHECK(f, lo) check(f, lo);
  HS(CHECK)
  uart_on();
  uart_put(n);
  uart_put(bad);
  return 0;
}

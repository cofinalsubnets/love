/* struct copies and zero fills past a few bytes run as holo's byte loops: a count of n % 256 turns,
 * then a 256 for each whole 256 left. copies of 7, 256 and 300 bytes, and locals of 256 and 300
 * zeroed, each beside a guard byte the loop must leave; the uart says how many bytes went wrong */
#include <stdint.h>
#include "uart.h"

struct a { uint8_t b[7]; };
struct b { uint8_t b[256]; };
struct c { uint8_t b[300]; };

struct { struct a s; uint8_t g; struct a d; uint8_t h; } A;
struct { struct b s; uint8_t g; struct b d; uint8_t h; } B;
struct { struct c s; uint8_t g; struct c d; uint8_t h; } C;
static uint8_t bad;

__attribute__((noinline)) static void cpa(struct a *d, struct a const *s) { *d = *s; }
__attribute__((noinline)) static void cpb(struct b *d, struct b const *s) { *d = *s; }
__attribute__((noinline)) static void cpc(struct c *d, struct c const *s) { *d = *s; }

static void fill(uint8_t *p, uint16_t n, uint8_t k) { for (uint16_t i = 0; i < n; i++) p[i] = (uint8_t) (i * 7 + k); }
static void same(uint8_t const *p, uint16_t n, uint8_t k) { for (uint16_t i = 0; i < n; i++) if (p[i] != (uint8_t) (i * 7 + k)) bad++; }
static void zero(uint8_t const *p, uint16_t n) { for (uint16_t i = 0; i < n; i++) if (p[i]) bad++; }

__attribute__((noinline)) static void zb(void) { struct b z = {{0}}; zero(z.b, sizeof z.b); cpb(&B.d, &z); }
__attribute__((noinline)) static void zc(void) { struct c z = {{0}}; zero(z.b, sizeof z.b); cpc(&C.d, &z); }

int main(void) {
  A.g = A.h = B.g = B.h = C.g = C.h = 0x5a;
  fill(A.s.b, 7, 1); cpa(&A.d, &A.s); same(A.d.b, 7, 1);
  fill(B.s.b, 256, 2); cpb(&B.d, &B.s); same(B.d.b, 256, 2);
  fill(C.s.b, 300, 3); cpc(&C.d, &C.s); same(C.d.b, 300, 3);
  zb(); zero(B.d.b, 256);
  zc(); zero(C.d.b, 300);
  if (A.g != 0x5a || A.h != 0x5a || B.g != 0x5a || B.h != 0x5a || C.g != 0x5a || C.h != 0x5a) bad++;
  uart_on();
  uart_put(bad);
  return 0;
}

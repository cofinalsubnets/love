/* bitfields in a unit of two words (avr's long, a 32-bit target's long long), read and written in place */
#include <stdint.h>
struct c { uint32_t b:8, g:8, r:8, a:8; };
struct w { uint32_t lo:5; int32_t mid:14; uint32_t hi:13; };
struct c cs[4];

static int rd(struct c *p) { return p->b + 3 * p->g + 5 * p->r + 7 * p->a; }

int main(void) {
	struct w w = {0};
	for (int i = 0; i < 4; i++) cs[i].b = i + 1, cs[i].g = 40 + i, cs[i].r = 200 + i, cs[i].a = 0;
	cs[2].g++;
	cs[3].a = 255;
	w.lo = 21, w.mid = -4000, w.hi = 8000;
	w.mid += 7;
	int s = rd(&cs[0]) + rd(&cs[2]) + rd(&cs[3]);
	return (s != 5196) + 2 * (w.lo != 21 || w.mid != -3993 || w.hi != 8000) + 4 * (cs[1].r != 201);
}

/* bitfields in a 64-bit unit: two words on a 32-bit target, one on a 64-bit one */
#include <stdint.h>
struct q { uint64_t x:20, y:30, z:14; };
struct s { int64_t a:3, b:40, c:21; };

int main(void) {
	struct q q = {0};
	struct s s = {0};
	q.x = 1000000, q.y = 999999999, q.z = 12345;
	q.y -= 9;
	s.a = -3, s.b = -549755813000LL, s.c = 1048575;
	s.b += 1000;
	return (q.x != 1000000 || q.y != 999999990 || q.z != 12345) + 2 * (s.a != -3 || s.b != -549755812000LL || s.c != 1048575);
}

/* a value a conditional's arms join is no literal, though the last arm laid one: a long added,
 * anded and compared with one. main answers a bit a reading, held to gcc */

typedef unsigned long ul;

__attribute__((noinline)) static ul add(ul s, int i, ul v) { s += i < 48 ? v : 0; return s; }
__attribute__((noinline)) static ul and(ul s, int i, ul v) { return s & (i < 48 ? v : 0xffffffffUL); }
__attribute__((noinline)) static int lt(ul s, int i, ul v) { return s < (i < 48 ? v : 0); }
__attribute__((noinline)) static ul sub(ul s, int i, ul v) { return (i < 48 ? v : 0) - s; }

int main(void) {
	int r = 0;
	r |= (add(1, 3, 70000) == 70001) << 0;
	r |= (add(1, 50, 70000) == 1) << 1;
	r |= (and(0x12345, 3, 0x1ff) == 0x145) << 2;
	r |= (and(0x12345, 50, 0x1ff) == 0x12345) << 3;
	r |= (lt(1, 3, 5) == 1) << 4;
	r |= (lt(1, 50, 5) == 0) << 5;
	r |= (sub(1, 3, 70000) == 69999) << 6;
	r |= (sub(1, 50, 70000) == (ul) -1) << 7;
	return r;
}

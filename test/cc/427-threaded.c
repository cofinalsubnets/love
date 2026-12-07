/* a threaded interpreter: every op ends in its own goto *, two ops fall through into the
 * next label, one dispatches from inside a loop and one from both arms of an if. the
 * answer is the first program that disagrees */
enum { PUSH, ADD, INC2, INC, DUP, MUL, DEC, JNZ, SKIPZ, SUM, HALT };
__attribute__((noinline)) static long run(const signed char *pc) {
  static void *const op[] = { &&push, &&add, &&inc2, &&inc, &&dup, &&mul, &&dec, &&jnz, &&skipz, &&sum, &&halt };
  long st[16], *sp = st;
#define NEXT goto *op[*pc++]
  NEXT;
push: *sp++ = *pc++; NEXT;
add: sp--; sp[-1] += sp[0]; NEXT;
inc2: sp[-1]++;
inc: sp[-1]++; NEXT;
dup: sp[0] = sp[-1]; sp++; NEXT;
mul: sp--; sp[-1] *= sp[0]; NEXT;
dec: sp[-1]--;
  if (sp[-1] < -100) goto halt;
  NEXT;
jnz: { int d = *pc++; if (sp[-1]) { pc += d; NEXT; } else { sp--; NEXT; } }
skipz: if (!sp[-1]) pc++; NEXT;
sum: { long n = *--sp, a = 0;
       while (n > 0) { a += n--; if (a > 1000) { *sp++ = -1; NEXT; } }
       *sp++ = a; NEXT; }
halt: return sp > st ? sp[-1] : -99; }
int main(void) {
  static const signed char a[] = { PUSH, 3, PUSH, 4, ADD, INC2, DUP, MUL, HALT };
  static const signed char b[] = { PUSH, 0, PUSH, 5, DEC, JNZ, -3, INC, HALT };
  static const signed char c[] = { PUSH, 0, SKIPZ, HALT, PUSH, 7, SKIPZ, INC2, HALT };
  static const signed char d[] = { PUSH, 10, SUM, PUSH, 100, SUM, ADD, HALT };
  static const signed char e[] = { PUSH, -99, DEC, DEC, DEC, INC, HALT };
  if (run(a) != 81) return 1;
  if (run(b) != 1) return 2;
  if (run(c) != 9) return 3;
  if (run(d) != 54) return 4;
  if (run(e) != -101) return 5;
  return 0; }

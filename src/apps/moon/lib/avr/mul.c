/* avr's widening multiplies, the bodies avrmul.o calls under gcc's names: a short by a
 * short, or by a long, answered in r25:r22 */
unsigned long __c_umulhisi3(unsigned a, unsigned b) { return (unsigned long) a * b; }
long __c_mulhisi3(int a, int b) { return (long) a * b; }
long __c_usmulhisi3(unsigned a, int b) { return (long) a * b; }
unsigned long __c_muluhisi3(unsigned a, unsigned long b) { return a * b; }
long __c_mulshisi3(int a, long b) { return a * b; }

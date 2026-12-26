/* a library's thread-locals: its own, static and exported, and two from the program */
struct s { char c; long v[4]; double d; };
_Thread_local int shown = 5;
_Thread_local struct s st = {1, {2, 3, 4, 5}, 2.5};
static _Thread_local int hid = 7;
static _Thread_local char big[300] __attribute__((aligned(64)));
static _Thread_local long zeros[9];
static _Thread_local int *self = 0;
extern _Thread_local int theirs;
extern _Thread_local long theirarr[4];
int two(int a, int b, int c, int d) { return a * 1000 + b * 100 + c * 10 + d; }
int *addr(void) { return &hid; }
int *addrs(void) { return &shown; }
long at(int i) { return st.v[i] + zeros[i]; }
int bump(int k) { hid += k; shown++; big[k] = k; zeros[k & 3] += k; return hid; }
int args(int a) { return two(a, hid & 7, shown & 7, theirs & 7); }
double mixed(double x, int i) { return x * st.d + i * st.c + theirarr[i & 3]; }
int pick(int c) { return c ? hid : shown; }
int max(void) { return hid > shown ? hid : shown; }
int aligned(void) { return ((unsigned long)big & 63) == 0; }
int once(void) { if (!self) self = &hid; return *self == hid && self == &hid; }
int swap(int i) { int t = theirs; theirs = hid; hid = t; theirarr[i] = t; return theirs - hid; }
unsigned long far(void) { return (char *)&big[200] - &big[0]; }
char low(void) { return (char)zeros[1]; }

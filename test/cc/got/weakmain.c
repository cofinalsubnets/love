/* the other half: what weak.c finds present */
int have[2] = {7, 8}; int havef(int x) { return x + 1; }
int weak(void);
int main(void) { return weak(); }

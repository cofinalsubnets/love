/* gcc's half, -fPIC -fno-plt: every extern through its got slot, each call through it too */
extern int gv, garr[4];
extern int gf(int);

int *peer_addr(void) { return &gv; }
int peer_sum(void) { return gv + garr[2] + gf(3); }
int (*peer_fp(void))(int) { return gf; }
int peer_tail(int x) { return gf(x); }

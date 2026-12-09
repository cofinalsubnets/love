/* mooncc's half: the definitions gcc's got loads reach, relaxed by the link */
int gv = 40, garr[4] = {1, 2, 300, 4};
int gf(int x) { return x * 1000; }

int *peer_addr(void);
int peer_sum(void);
int (*peer_fp(void))(int);
int peer_tail(int);

int main(void) {
  if (peer_addr() != &gv) return 1;
  if (peer_sum() != 3340) return 2;
  if (peer_fp() != gf) return 3;
  if (peer_tail(7) != 7000) return 4;
  return 0; }

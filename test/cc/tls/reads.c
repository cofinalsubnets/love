/* another compiler's reach of laid.c's thread-locals */
extern __thread int laid, laidz;
int their_get(void) { return laid * 100 + laidz; }
void their_set(int x) { laid = x, laidz = x + 1; }
int *their_at(void) { return &laidz; }

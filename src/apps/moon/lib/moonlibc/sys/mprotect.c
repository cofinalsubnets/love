#include "../impl.h"

int mprotect(void *a, size_t n, int prot) { return (int) er(sc3(NR_mprotect, (long) a, n, prot)); }

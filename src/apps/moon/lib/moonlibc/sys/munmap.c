#include "../impl.h"

int munmap(void *a, size_t n) { return (int) er(sc2(NR_munmap, (long) a, n)); }

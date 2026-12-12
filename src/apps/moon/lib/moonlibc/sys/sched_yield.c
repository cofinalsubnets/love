#include "../impl.h"
#include <sched.h>

int sched_yield(void) { return (int) er(sc0(NR_sched_yield)); }

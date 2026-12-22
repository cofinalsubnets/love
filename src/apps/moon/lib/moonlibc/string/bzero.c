#include "../impl.h"
#include <strings.h>

void bcopy(void const *s, void *d, size_t n) { memmove(d, s, n); }
void bzero(void *d, size_t n) { memset(d, 0, n); }

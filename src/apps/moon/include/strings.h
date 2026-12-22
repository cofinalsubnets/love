#pragma once
/* string.h already declares the case-blind compares and ffs */
#include <string.h>
/* the old copy and clear: bcopy's overlap is memmove's */
void bcopy(void const *, void *, size_t), bzero(void *, size_t);

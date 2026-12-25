/* own.c's far thread-locals, defined in a second file */
_Thread_local int far = 11;
__thread int farz;
int *far_addr(void) { return &far; }

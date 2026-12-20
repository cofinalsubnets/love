#pragma once
#include <sys/types.h>
#define PROT_NONE  0
#define PROT_READ  1
#define PROT_WRITE 2
#define PROT_EXEC  4
#define MAP_SHARED    1
#define MAP_PRIVATE   2
#define MAP_FILE      0
#define MAP_FIXED     16
#ifdef __mips__
#define MAP_ANONYMOUS 2048
#define MAP_ANON      2048
#define MAP_POPULATE  65536
#else
#define MAP_ANONYMOUS 32
#define MAP_ANON      32
#define MAP_POPULATE  32768
#endif
#define MAP_FAILED ((void*)(-1))
#define MADV_NORMAL    0
#define MADV_DONTFORK 10
#define MADV_DOFORK   11
int madvise(void*, size_t, int);
#define MS_ASYNC      1
#define MS_INVALIDATE 2
#define MS_SYNC       4
int msync(void*, unsigned long, int), mincore(void*, unsigned long, unsigned char*);
void *mmap(void*, size_t, int, int, int, off_t);
int munmap(void*, size_t), mprotect(void*, size_t, int);
#define MREMAP_MAYMOVE 1
#define MREMAP_FIXED   2
void *mremap(void*, unsigned long, unsigned long, int, ...);
#define MFD_CLOEXEC 1
int memfd_create(char const*, unsigned int);

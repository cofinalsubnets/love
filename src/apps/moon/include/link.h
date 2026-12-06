#pragma once
/* dl_iterate_phdr over elf.h's structures, as glibc's link.h lays it */
#include <elf.h>
#ifdef __ILP32__
#define ElfW(t) Elf32_##t
#else
#define ElfW(t) Elf64_##t
#endif
struct dl_phdr_info {
  ElfW(Addr)        dlpi_addr;
  char const       *dlpi_name;
  ElfW(Phdr) const *dlpi_phdr;
  ElfW(Half)        dlpi_phnum;
};
int dl_iterate_phdr(int (*)(struct dl_phdr_info*, unsigned long, void*), void*);

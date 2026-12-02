#pragma once
#ifdef __AVR__
/* avr's widths are the compiler's: a 16-bit size and difference */
typedef __SIZE_TYPE__ size_t;
typedef __PTRDIFF_TYPE__ ssize_t;
typedef __PTRDIFF_TYPE__ ptrdiff_t;
#else
typedef unsigned long size_t;
typedef long ssize_t;
typedef long ptrdiff_t;
#endif
#ifdef __WCHAR_TYPE__
typedef __WCHAR_TYPE__ wchar_t;   /* the ABI's, or -fshort-wchar's unsigned short */
#else
typedef int  wchar_t;
#endif
#define NULL ((void*)0)
#define offsetof(t, m) ((size_t) &(((t*)0)->m))

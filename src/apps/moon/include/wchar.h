#pragma once
#include <stddef.h>
/* the c locale's restartable conversions only: ascii, a byte past 0x7f is EILSEQ */
typedef unsigned int wint_t;
typedef struct { int count; unsigned value; } mbstate_t;
#define WEOF      ((wint_t) 0xffffffffu)
#ifdef __WCHAR_MAX__
#define WCHAR_MIN __WCHAR_MIN__
#define WCHAR_MAX __WCHAR_MAX__
#else
#define WCHAR_MIN (-2147483647 - 1)
#define WCHAR_MAX 2147483647
#endif
wint_t btowc(int);
int wctob(wint_t), mbsinit(mbstate_t const *);
size_t mbrlen(char const *, size_t, mbstate_t *),
       mbrtowc(wchar_t *, char const *, size_t, mbstate_t *), wcrtomb(char *, wchar_t, mbstate_t *),
       mbsrtowcs(wchar_t *, char const **, size_t, mbstate_t *),
       wcsrtombs(char *, wchar_t const **, size_t, mbstate_t *), wcslen(wchar_t const *);
int wcscmp(wchar_t const *, wchar_t const *), wcsncmp(wchar_t const *, wchar_t const *, size_t),
    wcscoll(wchar_t const *, wchar_t const *), wmemcmp(wchar_t const *, wchar_t const *, size_t);
wchar_t *wcsstr(wchar_t const *, wchar_t const *), *wcschr(wchar_t const *, wchar_t),
        *wcsrchr(wchar_t const *, wchar_t), *wcspbrk(wchar_t const *, wchar_t const *),
        *wcscpy(wchar_t *, wchar_t const *), *wcsncpy(wchar_t *, wchar_t const *, size_t),
        *wcscat(wchar_t *, wchar_t const *), *wcsncat(wchar_t *, wchar_t const *, size_t),
        *wcstok(wchar_t *, wchar_t const *, wchar_t **), *wcsdup(wchar_t const *),
        *wmemchr(wchar_t const *, wchar_t, size_t), *wmemcpy(wchar_t *, wchar_t const *, size_t),
        *wmemmove(wchar_t *, wchar_t const *, size_t), *wmemset(wchar_t *, wchar_t, size_t);
size_t wcsspn(wchar_t const *, wchar_t const *), wcscspn(wchar_t const *, wchar_t const *),
       wcsxfrm(wchar_t *, wchar_t const *, size_t), wcsnlen(wchar_t const *, size_t);
/* the c locale's columns: a printable ascii character is one, nul none, the rest -1 */
int wcwidth(wchar_t), wcswidth(wchar_t const *, size_t);

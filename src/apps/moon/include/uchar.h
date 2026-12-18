#pragma once
#include <wchar.h>
/* u"" and U"" elements: utf-16 and utf-32 code units */
typedef __UINT_LEAST16_TYPE__ char16_t;
typedef __UINT_LEAST32_TYPE__ char32_t;
size_t mbrtoc16(char16_t *, char const *, size_t, mbstate_t *), c16rtomb(char *, char16_t, mbstate_t *);
size_t mbrtoc32(char32_t *, char const *, size_t, mbstate_t *), c32rtomb(char *, char32_t, mbstate_t *);

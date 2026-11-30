/* a prefixed char constant has its prefix's type (C11 6.4.4.4): u char16_t, U char32_t, L wchar_t,
 * the wide strings' element types. 0 is agreement, else the first failing check's number. */
typedef __typeof__(u""[0]) c16;
typedef __typeof__(U""[0]) c32;
typedef __typeof__(L""[0]) wch;

int main(void)
{
	if (sizeof(u'a') != sizeof(c16)) return 1;
	if (sizeof(U'a') != sizeof(c32)) return 2;
	if (sizeof(L'a') != sizeof(wch)) return 3;
	if (!_Generic(u'a', c16: 1, default: 0)) return 4;
	if (!_Generic(U'a', c32: 1, default: 0)) return 5;
	if (!_Generic(L'a', wch: 1, default: 0)) return 6;
	if (u'ä' != 0xe4 || U'\U0001F600' != 0x1F600 || L'ä' != 0xe4) return 7;
	if ((sizeof(int) > sizeof(c16)) != (u'a' - 98 < 0)) return 8;  /* char16_t promotes to int, or unsigned where int is no wider */
	if (U'a' - 98 < 0) return 9;                       /* char32_t is unsigned and wide: it wraps */
	if (_Generic('a', int: 0, default: 1)) return 10;  /* the plain constant stays int */
	static const unsigned short t[] = { u'x', U'y', L'z' };
	if (t[0] != 120 || t[1] != 121 || t[2] != 122) return 11;
	switch (U'\U0001F600') { case U'\U0001F600': break; default: return 12; }
	return 0;
}

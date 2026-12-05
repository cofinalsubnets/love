/* a bitfield as _Generic's controlling expression, read through a typeof and a cast: its
   default arm is the field itself, and a cast to the typeof that answers. 8 and 16 wide, the
   widths gcc's typeof can take there. no libc */
struct cfg { unsigned int lo:4; unsigned int ver:8; unsigned int w:16; unsigned int hi:4; };
struct sw { int n; struct cfg config; };
#define UNS(x) _Generic((x), unsigned char: (unsigned char)0, unsigned short: (unsigned short)0, \
	unsigned int: (unsigned int)0, signed int: (unsigned int)0, unsigned long: (unsigned long)0, \
	default: (x))
#define GET(mask, reg) ((typeof(mask))(((typeof(UNS(reg)))(reg) & (mask)) >> __builtin_ctzl(mask)))

static unsigned major(const struct sw *s) { return GET(0xe0UL, s->config.ver); }
static unsigned wide(const struct sw *s) { return GET(0xff00UL, s->config.w); }

int main(void)
{
	struct sw s = { 1, { 0xb, 0xa5, 0x5a12, 0x3 } };
	if (major(&s) != 5 || wide(&s) != 0x5a) return 1;
	if ((unsigned long)(UNS(s.config.ver) + s.config.ver) != 0xa5) return 2;
	if (sizeof(UNS(s.config.hi) + 0) != sizeof(int)) return 3;
	return 0;
}

/* a computed goto inside a cleanup's scope, to a label in that same scope: it leaves nothing
   behind, so the cleanup runs once, at the scope's end. no libc */
static int ran, tries;
static void fini(int *p) { ran += *p; }

static int retry(void)
{
	{
		int v __attribute__((cleanup(fini))) = 5;
		void *again;
	top:
		again = &&top;
		if (++tries < 3)
			goto *again;
		if (ran) return 1;
	}
	return ran == 5 && tries == 3 ? 0 : 2;
}

int main(void)
{
	return retry();
}

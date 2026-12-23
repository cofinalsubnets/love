// kmain.c's faces to the seam files (sys.c, x64/proc.c, efi.c, the arch files): stdint and
// stdbool alone, since sys.c and proc.c build on moonlibc's impl.h, not love.h. k.h includes
// it, so kmain's definitions are checked against it
#pragma once
#include <stdint.h>
#include <stdbool.h>

// the higher-half direct map: physical P at khhdm + P; 0 = identity-mapped
extern uintptr_t khhdm;

// the kernel heap (kmallocw*, kfree) and libc's (k_grab, k_drop)
void *kmallocw(uintptr_t n), *kmallocwa(uintptr_t n, uintptr_t a), *k_grab(uintptr_t n);
void kfree(void *p), k_drop(void *p);
void k_ram(uintptr_t *all, uintptr_t *spare);  // the heap's words, all and free
extern uintptr_t k_upfree;                     // ..pages a process's runs hold free, counted as spare
void k_ram_span(uintptr_t *lo, uintptr_t *hi);  // ..and the physical bounds of the ram it holds
// linux's struct sysinfo, as sys.c answers it
struct k_sysinfo {
  long uptime;
  unsigned long loads[3], totalram, freeram, sharedram, bufferram, totalswap, freeswap;
  unsigned short procs, pad;
  unsigned long totalhigh, freehigh;
  unsigned int mem_unit;
  char tail[8]; };
uintptr_t k_clock_ms(void);            // ms since the epoch, the kernel's one scale
uintptr_t k_boot_ms(void);             // ms since boot: the monotonic clocks

// input: kq takes one byte; the rest are the wasm host's and the boards' feeds
void kq(uint8_t b);
void k_kb_poll(void);
void k_pointer(uint32_t how, uint32_t b, uint32_t y, uint32_t x);
void k_paste_in(uint8_t const *s, long n), k_paste_end(void);
void k_scan_put(uint8_t b);
bool k_scan_armed(void);
extern bool k_no_image;           // the boot line's image=none

// the ramfs path faces, each 0 or a negative errno; readlink answers a count
struct k_st { uintptr_t size, ms, mode, ino, dev, ams; };   // ams: the last read's time
#define k_omit UINTPTR_MAX                     // a time utime leaves as it is
int k_fs_open(char const *p, uintptr_t pn, char m),
    k_fs_stat(char const *p, uintptr_t pn, struct k_st *st, bool follow),
    k_fs_mkdir(char const *p, uintptr_t pn, uintptr_t mode),
    k_fs_mkfifo(char const *p, uintptr_t pn, uintptr_t mode),
    k_fs_rmdir(char const *p, uintptr_t pn),
    k_fs_unlink(char const *p, uintptr_t pn),
    k_fs_rename(char const *o, uintptr_t on, char const *n, uintptr_t nn),
    k_fs_symlink(char const *t, uintptr_t tn, char const *p, uintptr_t pn),
    k_fs_chdir(char const *p, uintptr_t pn),
    k_fs_getcwd(char *b, uintptr_t n),
    k_fs_chmod(char const *p, uintptr_t pn, uintptr_t mode),
    k_fs_utime(char const *p, uintptr_t pn, uintptr_t ams, uintptr_t ms),   // k_omit keeps one
    k_fs_statfs(char const *p, uintptr_t pn);       // 0 on the ramfs, whose room is the heap's
intptr_t k_fs_readlink(char const *p, uintptr_t pn, char *b, uintptr_t n);
void k_fs_cwd_swap(char *cwd, uintptr_t *n);

// the fd faces, g-free: which task runs never crosses this seam
long k_fd_pipe(int fds[2]),
     k_fd_dup(int src, int at),
     k_fd_dup3(int src, int dst),
     k_fd_stat(int fd, struct k_st *st),
     k_fd_name(int fd, char *b, uintptr_t n),     // what /dev/fd/N links to
     k_fd_dents(int fd, void *buf, long cap),
     k_fs_opendir(char const *p, uintptr_t pn),
     k_fd_chdir(int fd),
     k_fd_write(int fd, void const *b, long n),
     k_fd_read(int fd, void *b, long n),
     k_fd_close(int fd),
     k_fd_lseek(int fd, long off, int whence),
     k_fd_truncate(int fd, long n);
bool k_fd_blocks(int fd);
unsigned char const *k_fd_fixed(int fd, uintptr_t *n);   // bytes that never move or change, or NULL
int k_fd_term(int fd, int set, int *raw, uintptr_t *rows, uintptr_t *cols),
    k_fd_resize(int fd, uintptr_t rows, uintptr_t cols);
long k_fd_ptmx(void), k_fd_pts(unsigned n);                   // /dev/ptmx's master, locked; /dev/pts/N's slave
bool k_pts_live(unsigned n);
int k_pty_side(int fd, int *n),                               // 1 master, 2 slave, 0 neither; n its N
    k_pty_lock(int fd, bool on);                              // TIOCSPTLCK
void k_con_sigs(void);                                        // the console's signal keys, sent at a pump
long k_fd_fg(int fd, long set), k_fd_pfg(int fd, long set);   // the foreground: a task group's, a process group's
// a terminal's session, the processes' (sys.c's): its id, 0 none; pg: its foreground is a process group
struct k_tjob { int sid; bool pg; };
struct k_tjob *k_fd_tjob(int fd);      // NULL: not a terminal
// the kernel's own rows: fd.c reaches them through moonlibc and sys.c
struct wait_fd;
bool k_row_ready(int fd, int events);
void k_row_close(int fd);
bool k_fs_rdonly(int fd);                   // a ramfs file opened for reading
int k_fd_fifo(int fd, uint32_t *gen);       // kfs.c's fifo rows: sides, the other's opens
bool k_fd_fifo_met(int fd, uint32_t gen);
long k_fd_readk(int fd, void *b, long n), k_fd_writek(int fd, void const *b, long n),
     k_poll(struct wait_fd *fds, long n, uintptr_t ms, bool once);
// a signalfd's row: the signals it takes, shared by its dups; sys.c answers its reads and polls
// from the reader's own pending set
long k_fd_sigfd(uint64_t mask);
long k_fd_bell(void);                      // the bell's row: ready while a ring is unheard
void k_bell(void), k_bell_hear(void);      // ring it; the pump has heard every ring so far
uint64_t *k_fd_sigmask(int fd);        // NULL: not a signalfd
// the signals whose default leaves the process be: CHLD CONT URG WINCH; and the stops, STOP TSTP
// TTIN TTOU, whose default holds it till a SIGCONT
#define k_sig_dflign(s) ((s) == 17 || (s) == 18 || (s) == 23 || (s) == 28)
#define k_sig_stop(s)   (19 <= (s) && (s) <= 22)
// sys.c's: sig to a pid (who > 0) or a group (who < 0), from the kernel; whether pid is held
// by a stop
void k_proc_signal(long who, int sig);
bool k_proc_held(long pid);
void k_proc_fifo_drop(long pid);           // a signal broke off its call: a waiting fifo end goes

void k_reset(void);
// the paper (kwords.c), as screen.c asks it through sys.c, clear of horn's numbers
#define NR_paper 0x4050
#define NR_scan  0x4051
#define NR_show  0x4052
#define NR_grab  0x4053
#define NR_text  0x4054
long k_paper(int on, intptr_t v[2]), k_scan(intptr_t v[4]), k_show(uint8_t const *s, uintptr_t n, intptr_t y0, intptr_t y1),
     k_grip(int how, intptr_t x, intptr_t y), k_text(void);
// processes (sys.c): a syscall from one, and its seat words; each holds up to k_proc_fds fds
#define k_proc_fds 1024
#define k_ustack (1u << 20)                 // and a stack of this, its RLIMIT_STACK
long k_proc_call(long pid, long n, long a, long b, long c, long d, long e, long f);
void **k_proc_seat(long pid);
// ..and the machine's: sig offered (1 kept, 2 dropped, 0 the default is sys.c's), the lowest
// pending of a mask taken (its sender, code and status), the pending set
int k_proc_sig(void *m, int sig, int from, int code, int st);
int k_proc_sigtake(void *m, uint64_t mask, int *from, int *code, int *st);
uint64_t k_proc_sigpend(void *m);
unsigned char const *k_proc_fixed(long pid, long fd, uintptr_t *n);   // k_fd_fixed by pid's fd

// the card (hda.c, wasm/horn.c, a board's main.c), as horn.c asks it through sys.c: numbers clear
// of any syscall table, which wasm's hypercalls wear too
#define NR_horn_open  0x4000
#define NR_horn_write 0x4001
#define NR_horn_lag   0x4002
#define NR_horn_close 0x4003
int k_horn_open(int rate);
intptr_t k_horn_write(unsigned char const *src, uintptr_t n);
uintptr_t k_horn_lag(void);
void k_horn_close(void);

# posix — the OS layer for love user programs

love user programs (and lush) get a real POSIX environment — files, processes, pipes, signals,
sockets — so people can write real apps. The design decision: **don't reimplement POSIX; expose
the one already under us.** On the host, love is already a Unix process — the OS layer isn't
something to build, it's something to *surface*. And it is **host-agnostic**: the target is the
POSIX standard, not a kernel, so the same nifs run on Linux and on the BSDs.

This is the **`nc` pattern, generalized.** nc wraps the socket syscalls as host nifs; the
POSIX layer is "do that for the rest of the syscall surface."

## Three strata

| stratum | what | host needs |
|---------|------|------------|
| **L0**  | host nifs over the real kernel (libc) | any POSIX host |
| **L1**  | same nifs, freestanding / raw syscalls | a kernel ABI |
| **L2**  | the freestanding KERNEL grows its own POSIX | bare metal |

L0 is what ships. L1 and L2 are the same *interface* reached without a host libc (L1) or
without a host at all (L2) — the surface is designed once at L0 and the backends swap
underneath.

### L0 — ride the host Unix

love-the-host-process already calls `read`/`write`/`malloc`. L0 widens that to the POSIX
surface as nifs:

> every host nif is `host_X` (an `love_noinline` syscall worker) + `lvm_X` (the VM
> tail wrapper) + a `nif_X[]` thread registered via `LvNif` in a `src/love/*.c` file
> (auto-globbed — no love.c/love.h/main.c edit; main.c is core). The fd→port path is
> free: `io_alloc(g,fd)` wraps any fd as a port with a close finalizer, and
> read/write then come free via getc/putc. The general-POSIX nifs wear the
> `posix_` C-symbol prefix (src/love/sys/posix.c: `lvm_posix_stat` &c); the love names stay
> the plain POSIX words.

The payoff: **lush is a real shell whose external commands are the host's programs** — love
runs `ls`/`grep`/`git` and pipes between them.

Gating mirrors nc: host-only `#ifdef`; the kernel (`kmain.c`) and wasm don't link `main.c` so
they auto-exclude; `prel.l` stays syscall-free; the smokes ride `test_hostnif`, not the portable
corpus.

### L1 — freestanding on a host ABI

The same nifs, but the binary is libc-free and issues raw syscalls (`syscall`/`svc`)
— converging the host build with the kernel's existing freestanding discipline
(`-ffreestanding -Wall -Wextra -Werror`). One small per-ABI backend (the syscall
instruction + the errno convention) replaces libc; the nif surface above is
unchanged. Drops a dependency, doesn't change the API.

### L2 — the freestanding kernel grows its own POSIX

When there's no Unix under you (the `inle` bare-metal kernel, `free/`), the kernel must
*be* the OS. This is the only stratum that's a real OS build: a ramfs VFS, an in-kernel process
model, signal delivery. The `k_sources[]` table in `kmain.c` is already vfs-shaped, so L2 grows
from there. One address space, tasks as the
processes, this surface answered against a ramfs.

## The concept → primitive map

| POSIX                          | love surface / backing                                   |
|--------------------------------|--------------------------------------------------------|
| process / thread               | **task** — `twirl`/`catch`/`landed?`/`freeze`/`pause` (the cooperative scheduler) |
| `fork`/`exec`/`waitpid`/`_exit`| `fork` `exec` `wait` `quit` (src/love/sys/posix.c)             |
| file descriptor                | **port** via `io_alloc` + the `k_sources[]` vtable  |
| `open`/`read`/`write`/`close`  | `open`/`close` + getc/putc; `lseek` over the raw-fd `openfd` lane |
| `dup2`/`pipe`                  | `dup` `dup2` `pipe` (a pair of fds)                    |
| `stat`/`mkdir`/`unlink`/readdir| `stat` `lstat` `statfs` `mkdir` `rmdir` `unlink` `readdir` `rename` `symlink` `readlink` `hardlink` `chmod` `chown` `utime` `umask` |
| `getrusage`                    | `rusage` — `(rusage 0)` this process, `(rusage -1)` the children reaped |
| `getrlimit`/`setrlimit`        | `rlimit` `setrlimit` — `(rlimit res which)` one bound, `(setrlimit res soft hard)`; -1 is unlimited, res an index (cpu fsize data stack core nproc nofile as) |
| the birth time                 | `birth` — `(birth path follow)`; `()` where the filesystem keeps none |
| `cwd` — `chdir`/`getcwd`       | `chdir` `cwd`                                           |
| signals — `sigaction`/`kill`   | **the condition system**: `signal`, `sigfd`/`sigtake`, `still` |
| environment                    | `getenv` `setenv` `environ`; cli.l parses argv          |
| ids — `getuid`/`getgid`        | `getuid` `getgid` (the REAL pair; no effective ids here) |
| exit codes / std streams       | `in`/`out`/`err` ports; `quit`                          |
| sockets (BSD)                  | **nc** — `connect`/`listen`/`accept`/`shutdown`/DNS (src/love/sys/sock.c) |
| time — `clock_gettime`         | `love_clock` / `(clock t)`                                |
| `select`/`poll`                | `wait_fds` / `ready` (the scheduler's core)       |

Two mappings are the elegant ones:

- **signals → conditions.** POSIX signal delivery is exactly a `raise`: a `SIGINT`
  becomes `(scare 'sigint pid)` routed to the installed `help`; a handler is a `help`
  policy; `welp` is the default disposition. No new mechanism — the condition system
  *is* the signal machinery. `sigfd` takes a signal LIST and turns any of them into perceive
  DATA, `(signo . pid)`, re-raisable through `help`.
- **fds → ports, select → `wait_fds`.** The cooperative scheduler already blocks
  tasks on fds and wakes the ready one. Two `spawn`ed pumps on two fds interleave with
  no select loop (this is why nc's bidirectional pump is ~free).

## Conventions

An effect op answers `()` on success | an errno **nom** (`'enoent`, `'eexist`, ..) |
`'badarg` on misuse; a value op answers the value | `()` absence | a nom | `'badarg`.
The rule: **if the C level set errno, it comes back as the nom naming it** — `love_err`
reads the vocabulary interned at boot (`g->errs`, every canonical name, `'eunknown`
for the numbering's blanks), so no error path allocates. A call refused upstairs,
before any syscall ran, answers `'badarg`, which is not a posix name, so the two can
never shadow. Success is `()`, the answer with nothing more to say: `!e` reads "it
worked" on an effect op, `nom? e` reads "it failed" on any op, and a specific reason
matches by name — kore's mv takes its cross-device lane on `(id? e 'exdev)`. a
failure is TRUTHY: never ask `? x` of a value op's answer — `hot?` is the port test,
`two?` the tuple test, `charm?`/`string?` the rest. The C seams underneath are
untouched: `kmain.c`'s `k_fs_*` and `__love_sys` answer 0-or-negative as every C face
must, and the nom is minted at the one place C meets love. The misuse axis is one
word now: `'badarg`, retiring the positive-EINVAL / `-1` / `-EINVAL` split.
`stat` answers `(size mtime-ms mode ns uid gid nlink blocks ino atime ctime dev rdev blksize)` — ns the
whole mtime in nanoseconds, one charm, cook's build-grade resolution; blocks is `st_blocks`,
512-byte units, which is DISK USAGE and not the size — or the nom (`'enoent` absent,
`'eacces` unreadable). `lstat` answers the same of the LINK itself. **the tail is append-only and a reader asks `tally` before reading past
`ns`**: the kernel's own stat (src/inle/kmain.c) answers the first four alone, an image tree having no
ownership to tell about, and kore's `stat`/`du` say so rather than reading a 0 someone might
believe. `statfs` answers `(bsize blocks bfree bavail files ffree frsize)` of the filesystem
holding a path, which `df` lays out — LINUX's call and no one else's: the BSDs spell it over
another struct, the syscall map leaves the row out, and one asks and hears `'enosys`. `rusage`
is the same shape of question about cpu: `(user sys)` in microseconds, of this process (0) or of
the children it has reaped (-1), which is how `time` prices a command it did not itself run.
`birth` answers a file's creation time in nanoseconds, `()` where the filesystem keeps none.
No `struct stat` here has a seat for one, so which call answers is the kernel's business and
moonlibc's to know (`sys/birth.c`, one door, `__love_osv` deciding): **the BSDs have carried it in
`struct stat` since 2003 and it comes out of the stat they already do** — the twin holds it and
the translators drop it — while linux, the one Unix that left it out, needs `statx(2)`. Each
spells "none" differently AND EVERY SPELLING READS AS A DATE: freebsd writes VNOVAL, -1, which
is 1969 (every devfs node); netbsd writes 0, which is 1970 (an FFSv1 inode has no field at all,
and that is what its install images lay); linux says so in the mask. All three are measured on
the osbox guests, and the nofollow bit is 0x200 on a BSD where linux's is 0x100 — lstat.c's
trap, and this call's. **Its own call rather than a fifteenth seat in the stat tuple**: `du`
and `ls` walk that tuple a million times a tree and owe nothing for a field only `stat`'s
report reads.
`openfd`'s mode 3 is O_CREAT|O_EXCL at 0600 — the one that FAILS on an existing name,
which is what makes a `mktemp` a claim and not a guess. `spawn` answers a pid or the
failure's nom, and a child that cannot exec `_exit(127)`s. `setenv` with a non-string value
unsets (the absence lane). Wrap at the call boundary — readdir/stat struct layouts and errno
values differ across Linux and the BSDs, so the `call_X` worker normalizes and love sees a stable
shape.

The shell's job control rides this: per-job process groups + tcsetpgrp handoff (`spawnio`
pg/fg, `ttyfg`, read back by `ttypg`), ^C/^Z to the foreground job only, jobs/fg/bg/&. a stop
signal to an ORPHANED group is discarded, so in-shell-pgrp children can never ^Z under a nested
session. On inle a process is a task and the same doors are the kernel's: `tether` puts a child on
a kernel pty (`openpty`: master, slave and a signal row), whose line discipline echoes, edits a
line at a time and turns ^C, ^\ and ^Z into a signal on the signal row; a watcher reads it and
`still`s the group `ttyfg` gave the terminal, and the master's close is a hangup. `still` ends a
task or a group where it stands, or holds it on a stop until a cont (`pause` and `resume`
underneath, wait answering 256+sig as the host's does), and `raw` sets the slave's flags as the
host's sets termios.
Task-level `freeze`/`pause` stays separate — **tasks are not processes**: a task is an in-VM green
thread (`twirl`/`freeze`), a process is a host pid (`fork`/`still`). Never cross them.

## Open

- **`fork` semantics without exec.** love's heap is a two-space copying GC; `fork` is a
  host-process primitive (copy-on-write at the OS level), orthogonal to the love heap — the
  child gets its own address space from the kernel. exec-after-fork is the safe pattern; a fork
  *without* exec (two live love VMs) needs thought.
- **Widening, as something asks**: the L0 surface grows a call at a time rather than by
  scaffolding.

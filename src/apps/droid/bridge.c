/* src/apps/droid/bridge.c -- the native activity an apk's love runs behind. built with
   `mooncc -t a64 -shared` against the phone's own libraries, it owns what only the app
   process may: the window, the input queue, logcat. love is the static binary shipped as
   lib/ABI/liblove.so, started as a child with LOVE_FACE naming a unix socket here, and
   LOVE_GLHELP naming lib/ABI/libglhelp.so, the gpu's helper, where the apk ships one.
   the wire, little-endian:
     love -> bridge  'F' u16 w u16 h u16 y u16 n, then n*w words 0x00rrggbb: rows y.. of a
                     w by h frame, each pixel the whole number of the window's that fit
                     'I' u8 on: the soft keyboard up, then toggled at each touch, or down
                     'B' u8 on: Back is love's, from the bottom of a stack, where it else backs out
                     'C' u32 n, then n bytes: a selection's text for the clipboard
                     'V': the clipboard's text asked for, as 'P' records
                     'D': the decks asked for, as 'D' records
                     'G' u8 id: that deck on the screen, 255 a new one
     bridge -> love  12-byte records (u8 kind, u8 a, u16 0, i32 b, i32 c):
                     'S' the window's visible part, b by c pixels, a=1 the soft keyboard is up,
                     a=2 what love drew is gone: all of it again, the size unchanged or not
                     'K' key a=down, b=android keycode, c=the character it types or 0
                     'T' touch a=action (0 down 1 up 2 move) + 4 * the finger, b c in frame pixels
                     'P' a paste's piece, a=its length, up to ten bytes from the third; a=0 ends it
                     'D' a deck: a=its id, b=its love's pid, c=1 on the screen; a=255 ends the list
   the face takes clients in a stack, love first and then any window it starts: the top has the
   screen, the input and the keyboard, the frames of those under it are read and let go. the top
   gone, the next has its keyboard back and an 'S' with a=2. a deck is one such stack; those not
   on the screen run on, their frames let go alike, and one coming back is told the same.
   sound is a second socket: love's horn (HORN=sock:PATH) says the rate as a u32, then
   s16 stereo frames, which a thread of their own plays through AAudio. the mic is a
   third (HORN_IN=sock:PATH): the rate word's top byte asks the channels, and an AAudio
   input stream's s16 frames go back. the gpu is a fifth (LOVE_GPU_FACE=PATH): glhelp (glhelp.c,
   built in) on a thread a connection, its first line the file it shares, drawing on the window
   while its love has the top of the deck on the screen. the framework is a fourth (LOVE_DROID=PATH), a session
   per connection, each op a record (u32 n, then n bytes: its letter, then words NUL-separated):
     'c' NAME            a class by the boot loader (android.*, java.*)
     'l' NAME            a class by the app's own loader, NAME dotted
     's' BYTES           a String of the utf-8 that follows
     'a'                 the activity, a Context
     'n' H SIG ARGS..    new H(ARGS), SIG the constructor's
     'm' H NAME SIG ARGS..   a method on H; 'k' the same, static on the class H
     'g' H NAME TYPE     a field of H; 'f' the same, static on the class H
     't' H               H.toString() as text; 'd' H lets H go
   an argument is a handle's number ("" for null) or a primitive in decimal; each answer is
   u32 n, then its kind and text: 'h' a handle, 'z' null, 'v' a primitive ("" for void), 't'
   text, 'x' the exception thrown, as its toString, 'e' a malformed op. ops run on the loop
   thread, so a call that blocks stalls the screen. every process love starts inherits the
   door: the app's own uid, no reach it lacks. assets/perms names the permissions to ask for at
   start, NUL-separated, but RECORD_AUDIO, the mic's, which is asked when an ear first opens: the
   ear waits on the answer, and one refused is closed.
   assets/argv holds love's arguments, NUL-separated; assets/app is laid in the data
   directory before each start, which is love's cwd and HOME. love inherits the app's own
   environment (android's ANDROID_* and PATH), and its PATH leads with DATA/bin, where love
   is linked under its own name and as open, a link handed on through the framework's door.
   when love, the bottom of a stack, ends the next deck has the screen, or with none left it is
   started again; the app ends as android ends it. with assets/stay, which holds the app's label, a
   foreground service keeps the process: the activity going leaves the decks running, the next
   takes them up, and a last love ending with no activity ends the app. */

typedef unsigned long size_t; typedef long ssize_t; typedef int pid_t; typedef unsigned uint32_t;

typedef struct ANativeActivityCallbacks {
  void (*onStart)(void *); void (*onResume)(void *); void *(*onSaveInstanceState)(void *, size_t *);
  void (*onPause)(void *); void (*onStop)(void *); void (*onDestroy)(void *);
  void (*onWindowFocusChanged)(void *, int);
  void (*onNativeWindowCreated)(void *, void *); void (*onNativeWindowResized)(void *, void *);
  void (*onNativeWindowRedrawNeeded)(void *, void *); void (*onNativeWindowDestroyed)(void *, void *);
  void (*onInputQueueCreated)(void *, void *); void (*onInputQueueDestroyed)(void *, void *);
  void (*onContentRectChanged)(void *, void const *); void (*onConfigurationChanged)(void *);
  void (*onLowMemory)(void *);
} ANativeActivityCallbacks;
typedef struct { ANativeActivityCallbacks *callbacks; void *vm, *env, *clazz;
  char const *internalDataPath, *externalDataPath; int sdkVersion; void *instance, *assetManager;
  char const *obbPath; } ANativeActivity;
typedef struct { int width, height, stride, format; void *bits; unsigned reserved[6]; } ANativeWindow_Buffer;
typedef struct { char const *dli_fname; void *dli_fbase; char const *dli_sname; void *dli_saddr; } Dl_info;
struct sockaddr_un { unsigned short family; char path[108]; };

int __android_log_write(int, char const *, char const *);
int ANativeWindow_setBuffersGeometry(void *, int, int, int);
int ANativeWindow_getWidth(void *); int ANativeWindow_getHeight(void *);
int ANativeWindow_lock(void *, ANativeWindow_Buffer *, void *);
int ANativeWindow_unlockAndPost(void *);
void *ALooper_prepare(int); void *ALooper_forThread(void); int ALooper_addFd(void *, int, int, int, void *, void *);
int ALooper_removeFd(void *, int); int ALooper_pollOnce(int, int *, int *, void **); void ALooper_wake(void *);
void AInputQueue_attachLooper(void *, void *, int, void *, void *); void AInputQueue_detachLooper(void *);
int AInputQueue_getEvent(void *, void **); int AInputQueue_preDispatchEvent(void *, void *);
void AInputQueue_finishEvent(void *, void *, int);
int AInputEvent_getType(void const *); int AInputEvent_getDeviceId(void const *); int AKeyEvent_getMetaState(void const *); int AKeyEvent_getAction(void const *); int AKeyEvent_getKeyCode(void const *);
/* armeabi-v7a is softfp: what android's side answers as a float comes back in core registers */
#ifdef __arm__
typedef unsigned fl32; typedef unsigned long long fl64;
static float f32of(fl32 x) { union { fl32 i; float f; } u = {x}; return u.f; }
static double f64of(fl64 x) { union { fl64 i; double d; } u = {x}; return u.d; }
#else
typedef float fl32; typedef double fl64;
#define f32of(x) (x)
#define f64of(x) (x)
#endif
int AMotionEvent_getAction(void const *); fl32 AMotionEvent_getX(void const *, size_t); fl32 AMotionEvent_getY(void const *, size_t);
size_t AMotionEvent_getPointerCount(void const *); int AMotionEvent_getPointerId(void const *, size_t);
void *AAssetManager_open(void *, char const *, int); void const *AAsset_getBuffer(void *);
long AAsset_getLength(void *); void AAsset_close(void *);
void *AAssetManager_openDir(void *, char const *); char const *AAssetDir_getNextFileName(void *); void AAssetDir_close(void *);
int dladdr(void const *, Dl_info *);
void *memcpy(void *, void const *, size_t); pid_t fork(void); int execve(char const *, char *const[], char *const[]); int pipe2(int[2], int); int fcntl(int, int, ...);
int dup2(int, int); int close(int); ssize_t read(int, void *, size_t); ssize_t write(int, void const *, size_t);
void _exit(int); pid_t waitpid(pid_t, int *, int); int kill(pid_t, int); int chdir(char const *);
int open(char const *, int, ...); int unlink(char const *);
int symlink(char const *, char const *); int mkdir(char const *, unsigned); char *getenv(char const *);
int socket(int, int, int); int bind(int, void const *, unsigned); int listen(int, int); int accept4(int, void *, void *, int);
void *mmap(void *, size_t, int, int, int, long); int munmap(void *, size_t);
int pthread_create(void *, void const *, void *(*)(void *), void *); int pthread_join(long, void **);
int pthread_mutex_lock(void *); int pthread_mutex_unlock(void *);
int snprintf(char *, size_t, char const *, ...);
struct timespec; int pthread_detach(long); int clock_gettime(int, struct timespec *);
int AAudio_createStreamBuilder(void **); int AAudioStreamBuilder_delete(void *);
void AAudioStreamBuilder_setSampleRate(void *, int); void AAudioStreamBuilder_setChannelCount(void *, int);
void AAudioStreamBuilder_setFormat(void *, int); void AAudioStreamBuilder_setPerformanceMode(void *, int);
int AAudioStreamBuilder_openStream(void *, void **);
int AAudioStream_requestStart(void *); int AAudioStream_write(void *, void const *, int, long long); int AAudioStream_close(void *);
void AAudioStreamBuilder_setDirection(void *, int); int AAudioStream_read(void *, void *, int, long long);
void *dlsym(void *, char const *); int usleep(unsigned); ssize_t send(int, void const *, size_t, int);
struct pollfd { int fd; short events, revents; }; int poll(struct pollfd *, unsigned long, int);
struct dirent { unsigned long long ino; long long off; unsigned short reclen; unsigned char type; char name[256]; };
void *opendir(char const *); struct dirent *readdir(void *); int closedir(void *);
int getsockopt(int, int, int, void *, unsigned *);
int glhelp_serve(int, void *(*)(void *, int, int, int), void *);

enum { LISTEN = 1, CONN, LOG, INPUT, HORN, EAR, DROID, SESS, GPU };
enum { O_WRONLY = 1, O_CREAT = 0100, O_TRUNC = 01000, O_NONBLOCK = 04000, O_CLOEXEC = 02000000 };

/* a session: a love, the windows it started in a stack, a socket of its own so they land here */
enum { NDECK = 8 };
typedef struct {
  int pid, lsock, csock, typing, back;    /* back: its love keeps Back, which else backs out */
  int under[3], utyping[3], nunder;       /* the clients csock covers, oldest first, and what each asked of the keyboard */
} deck;

typedef struct {
  ANativeActivity *a; void *vm, *looper, *win, *queue;   /* a is 0 between activities, stay's only; the act lock guards it */
  int ww, wh, fw, fh, logfd, logw, quit, hsock, esock, dsock, gsock, vh, shown;
  void *gl; int lost, gw;                 /* the gpu session drawing on the window, its picture's width; one that let it go */
  int bare;                               /* the client on top has not been told its pixels are gone */
  int baking, tick;                       /* love's first run lays its image, no client yet */
  deck decks[NDECK], *d;                  /* d is on the screen */
  int up, ears, stay;                     /* in sight (onStart to onStop); hear threads alive; the service keeps us */
  void *env, *kcm, *kload, *kget;         /* the loop thread's JNIEnv, KeyCharacterMap's class and methods */
  int resumed;                            /* ours in front: no dialog over us */
  int micp[2], mic, ask, earwait, micgen, micok;   /* the mic: pokes to the main thread; its grant; asked 1, our pause seen 2; the ears waiting, the answers, the last */
  void *main; long askt, mik[8];          /* the main thread's looper; when asked; the lock on earwait, micgen and micok */
  long th; long mu[8], act[8];            /* pthread_t, pthread_mutex_t (zero is unlocked) */
  char argv[2048], label[64]; long nargv;
  uint32_t *fb; size_t fbsz;              /* a frame as love sent it */
  char dir[512], data[512], sock[600], horn[600], ear[600], droid[600], gpu[600], line[2048]; int nline;
} br;

#define LOG(s) __android_log_write(4, "love", s)

/* the bridge a service's call and the next activity find: android hands them no context of ours */
static br *the;

static int readall(int fd, void *p, size_t n) {
  char *c = p;
  while (n) { ssize_t k = read(fd, c, n); if (k <= 0) return -1; c += k; n -= (size_t) k; }
  return 0;
}
static void rec(int fd, int kind, int a, int x, int y) {
  unsigned char r[12] = {(unsigned char) kind, (unsigned char) a};
  int v[2] = {x, y}; char const *s = (char const *) v;
  for (int i = 0; i < 8; i++) r[4 + i] = (unsigned char) s[i];
  if (fd >= 0) write(fd, r, 12);
}
static void put(br *b, int kind, int a, int x, int y) {
  pthread_mutex_lock(b->mu);
  rec(b->d->csock, kind, a, x, y);
  pthread_mutex_unlock(b->mu);
}

static void sized(br *b) {
  put(b, 'S', b->shown | b->bare << 1, b->ww, vis(b));
  b->bare = 0;
}

static int writeall(int fd, void const *p, size_t n) {
  char const *c = p;
  while (n) { ssize_t k = write(fd, c, n); if (k <= 0) return -1; c += k; n -= (size_t) k; }
  return 0;
}

static int vis(br *b) { return b->vh > 0 && b->vh < b->wh ? b->vh : b->wh; }

/* how many of the window's pixels a frame's pixel is: whole, so none is filtered; the gpu's
   picture's while it draws */
static int zoom(br *b) {
  int const w = b->gl ? b->gw : b->fw;
  return w && b->ww >= w ? b->ww / w : 1;
}

static void block(ANativeWindow_Buffer *o, int x, int y, int w, int h) {
  for (int j = y; j < y + h && j < o->height; j++)
    for (int i = x; i < x + w && i < o->width; i++) ((uint32_t *) o->bits)[(size_t) j * (size_t) o->stride + (size_t) i] = 0xffc0c0c0u;
}
/* a line in the columns of a 5x7 font, only the letters a first run says */
static void say(ANativeWindow_Buffer *o, char const *s, int y, int k) {
  static char const font[] =
    "a\x20\x54\x54\x54\x78" "b\x7f\x48\x44\x44\x38" "f\x08\x7e\x09\x01\x02" "g\x0c\x52\x52\x52\x3e"
    "i\x00\x44\x7d\x40\x00" "k\x7f\x10\x28\x44\x00" "n\x7c\x08\x04\x04\x78" "r\x7c\x08\x04\x04\x08"
    "s\x48\x54\x54\x54\x20" "t\x04\x3f\x44\x40\x20" "u\x3c\x40\x40\x20\x7c" ":\x00\x36\x36\x00\x00";
  int n = 0; while (s[n]) n++;
  for (int i = 0; i < n; i++)
    for (unsigned g = 0; g < sizeof font - 1; g += 6)
      if (font[g] == s[i])
        for (int c = 0; c < 5; c++)
          for (int r = 0; r < 7; r++)
            if (font[g + 1 + (unsigned) c] >> r & 1) block(o, (o->width - n * 6 * k) / 2 + (i * 6 + c) * k, y + r * k, k, k);
}
/* the window while a first run bakes, and a block that moves to show it lives. under the lock */
static void notice(br *b) {
  ANativeWindow_Buffer o;
  if (ANativeWindow_lock(b->win, &o, 0)) return;
  for (int y = 0; y < o.height; y++)
    for (int x = 0; x < o.width; x++) ((uint32_t *) o.bits)[(size_t) y * (size_t) o.stride + (size_t) x] = 0xff000000u;
  int k = (o.width < o.height ? o.width : o.height) / 120, y = o.height / 3;
  if (k < 1) k = 1;
  say(&o, "first run: baking", y, k);
  block(&o, b->tick * k * 2 % (o.width - 8 * k), y + 12 * k, 8 * k, 2 * k);
  ANativeWindow_unlockAndPost(b->win);
}

/* the frame swizzled onto the window's visible part, each pixel k by k; the rest black.
   under the lock */
static void paint(br *b) {
  int w = b->fw, ht = b->fh;
  if (b->gl) return;                           /* the gpu's */
  if (b->win && b->baking && !b->fb) notice(b);
  if (b->win && b->fb && w) {
    int k = zoom(b), vh = vis(b);
    ANativeWindow_Buffer o;
    if (!ANativeWindow_lock(b->win, &o, 0)) {
      for (int y = 0; y < o.height; y++) {
        uint32_t *d = (uint32_t *) o.bits + (size_t) y * (size_t) o.stride;
        int sy = y / k;
        if (y % k && y < vh && sy < ht) { memcpy(d, d - o.stride, (size_t) o.width * 4); continue; }
        uint32_t const *s = b->fb + (size_t) sy * (size_t) w;
        for (int x = 0; x < o.width; x++) {
          uint32_t v = y < vh && sy < ht && x / k < w ? s[x / k] : 0;
          d[x] = 0xff000000u | (v & 0xff00) | (v >> 16 & 0xff) | (v & 0xff) << 16;
        }
      }
      ANativeWindow_unlockAndPost(b->win);
    }
  }
}

/* the frame black, for the client taking it: a grid need not reach its edges. the lock held */
static void blank(br *b) {
  if (b->fb) for (size_t i = 0; i < (size_t) b->fw * (size_t) b->fh; i++) b->fb[i] = 0;
}

static int drain(int fd, size_t n) {
  char sink[4096];
  for (size_t k; n; n -= k) { k = n < sizeof sink ? n : sizeof sink; if (readall(fd, sink, k)) return -1; }
  return 0;
}

/* rows of a frame, kept whole here; a covered client's let go */
static int frame(br *b, int fd) {
  unsigned char h[8];
  if (readall(fd, h, 8)) return -1;
  int w = h[0] | h[1] << 8, ht = h[2] | h[3] << 8, y0 = h[4] | h[5] << 8, n = h[6] | h[7] << 8;
  size_t sz = (size_t) w * (size_t) ht * 4;
  if (y0 + n > ht) return -1;
  if (fd != b->d->csock) return drain(fd, (size_t) n * (size_t) w * 4);
  if (w != b->fw || ht != b->fh || !b->fb) {   /* a new size: a fresh black frame, the window's paint held off */
    pthread_mutex_lock(b->mu);
    if (sz > b->fbsz) {
      if (b->fb) munmap(b->fb, b->fbsz);
      b->fb = mmap(0, sz, 3, 0x22, -1, 0); b->fbsz = sz;
      if (b->fb == (void *) -1) b->fb = 0, b->fbsz = 0;
    }
    if (b->fb) for (size_t i = 0; i < (size_t) w * (size_t) ht; i++) b->fb[i] = 0;
    b->fw = b->fb ? w : 0; b->fh = ht;
    pthread_mutex_unlock(b->mu);
    if (!b->fb) return -1;
  }
  if (readall(fd, b->fb + (size_t) y0 * (size_t) w, (size_t) n * (size_t) w * 4)) return -1;
  pthread_mutex_lock(b->mu);
  paint(b);
  pthread_mutex_unlock(b->mu);
  return 0;
}

/* the soft keyboard, through the InputMethodManager: android 12 ignores NativeActivity's own
   ask, its view being no text editor, but takes a toggle; down is a hide from the window */
static void keyboard(br *b, void *e, int on) {
  if (!e || !b->a) return;
  void *const *t = *(void *const **) e;
  void *(*cls)(void *, void *) = t[31]; void *(*mid)(void *, void *, char const *, char const *) = t[33];
  void *(*callo)(void *, void *, void *, ...) = t[34]; void (*callv)(void *, void *, void *, ...) = t[61];
  int (*callz)(void *, void *, void *, ...) = t[37];
  void *(*str)(void *, char const *) = t[167]; void (*clear)(void *) = t[17];
  int (*push)(void *, int) = t[19]; void *(*pop)(void *, void *) = t[20];
  if (push(e, 16)) { clear(e); return; }
  void *ac = b->a->clazz;
  void *imm = callo(e, ac, mid(e, cls(e, ac), "getSystemService", "(Ljava/lang/String;)Ljava/lang/Object;"), str(e, "input_method"));
  if (imm && on) callv(e, imm, mid(e, cls(e, imm), "toggleSoftInput", "(II)V"), 2, 0);
  else if (imm) {
    void *w = callo(e, ac, mid(e, cls(e, ac), "getWindow", "()Landroid/view/Window;"));
    void *v = w ? callo(e, w, mid(e, cls(e, w), "getDecorView", "()Landroid/view/View;")) : 0;
    void *tok = v ? callo(e, v, mid(e, cls(e, v), "getWindowToken", "()Landroid/os/IBinder;")) : 0;
    if (tok) callz(e, imm, mid(e, cls(e, imm), "hideSoftInputFromWindow", "(Landroid/os/IBinder;I)Z"), tok, 0);
  }
  clear(e); pop(e, 0);
}

/* the part the soft keyboard leaves, asked of the decor view's insets (ime, 8) while love
   types: a whole screen's window is not resized for it. a change goes to love as its size */
static int imeover(int sys, int stable) { return sys > stable ? sys : 0; }
static void insets(br *b) {
  void *e = b->env; if (!e || !b->ww || !b->a) return;
  void *const *t = *(void *const **) e;
  void *(*cls)(void *, void *) = t[31]; void *(*mid)(void *, void *, char const *, char const *) = t[33];
  void *(*callo)(void *, void *, void *, ...) = t[34]; void *(*fid)(void *, void *, char const *, char const *) = t[94];
  int (*geti)(void *, void *, void *) = t[100]; void (*clear)(void *) = t[17];
  int (*calli)(void *, void *, void *, ...) = t[49];
  int (*push)(void *, int) = t[19]; void *(*pop)(void *, void *) = t[20];
  if (push(e, 16)) { clear(e); return; }
  void *ac = b->a->clazz, *w = callo(e, ac, mid(e, cls(e, ac), "getWindow", "()Landroid/view/Window;"));
  void *v = w ? callo(e, w, mid(e, cls(e, w), "getDecorView", "()Landroid/view/View;")) : 0;
  void *wi = v ? callo(e, v, mid(e, cls(e, v), "getRootWindowInsets", "()Landroid/view/WindowInsets;")) : 0;
  void *gi = wi ? mid(e, cls(e, wi), "getInsets", "(I)Landroid/graphics/Insets;") : 0;
  if (!gi) clear(e);                     /* before api 30: all of it, past the stable bars alone */
  void *in = gi ? callo(e, wi, gi, 8) : 0;
  int bot = in ? geti(e, in, fid(e, cls(e, in), "bottom", "I"))
          : wi && !gi ? imeover(calli(e, wi, mid(e, cls(e, wi), "getSystemWindowInsetBottom", "()I")),
                                calli(e, wi, mid(e, cls(e, wi), "getStableInsetBottom", "()I"))) : -1;
  clear(e); pop(e, 0);
  if (bot >= 0) b->shown = bot > 0;
  if (bot < 0 || bot >= b->wh || b->wh - bot == vis(b)) return;
  pthread_mutex_lock(b->mu); b->vh = b->wh - bot; paint(b); pthread_mutex_unlock(b->mu);
  sized(b);
}

/* what a key types: KeyCharacterMap.load(device).get(code, meta), through JNIEnv's table */
static int typed(br *b, void const *ev) {
  void *e = b->env; if (!e) return 0;
  void *const *t = *(void *const **) e;
  void (*clear)(void *) = t[17]; void (*dell)(void *, void *) = t[23];
  if (!b->kcm) {
    void *(*find)(void *, char const *) = t[6]; void *(*glob)(void *, void *) = t[21];
    void *(*mid)(void *, void *, char const *, char const *) = t[33], *(*smid)(void *, void *, char const *, char const *) = t[113];
    void *c = find(e, "android/view/KeyCharacterMap");
    if (!c) { clear(e); return 0; }
    b->kcm = glob(e, c); dell(e, c);
    b->kload = smid(e, b->kcm, "load", "(I)Landroid/view/KeyCharacterMap;");
    b->kget = mid(e, b->kcm, "get", "(II)I");
    clear(e);
  }
  if (!b->kload || !b->kget) return 0;
  void *(*cso)(void *, void *, void *, ...) = t[114]; int (*ci)(void *, void *, void *, ...) = t[49];
  void *m = cso(e, b->kcm, b->kload, AInputEvent_getDeviceId(ev));
  int u = m ? ci(e, m, b->kget, AKeyEvent_getKeyCode(ev), AKeyEvent_getMetaState(ev)) : 0;
  if (m) dell(e, m);
  clear(e);
  return u < 0 ? 0 : u;                   /* a dead key's accent is no character yet */
}

static void input(br *b) {
  void *e;
  while (b->queue && AInputQueue_getEvent(b->queue, &e) >= 0) {
    if (AInputQueue_preDispatchEvent(b->queue, e)) continue;
    int handled = 1;
    if (AInputEvent_getType(e) == 1) {
      int k = AKeyEvent_getKeyCode(e), down = AKeyEvent_getAction(e) == 0;
      handled = k != 24 && k != 25 && k != 164          /* the volume keys are the system's */
             && (k != 4 || b->d->nunder || b->d->back);   /* back backs out, or a window over a love takes it */
      if (handled) put(b, 'K', down, k, down ? typed(b, e) : 0);
    } else {
      int raw = AMotionEvent_getAction(e), ac = raw & 0xff, ix = raw >> 8 & 0xff, vh = vis(b);
      int t = ac == 0 || ac == 5 ? 0 : ac == 1 || ac == 6 || ac == 3 ? 1 : 2, one = ac != 2 && ac != 3;   /* a move and a cancel are every finger's */
      if (t == 0 && b->d->typing && !b->shown) keyboard(b, b->env, 1);
      for (size_t i = 0; b->ww && vh && b->fw && i < AMotionEvent_getPointerCount(e); i++)
        if (!one || (int) i == ix)
          put(b, 'T', t | AMotionEvent_getPointerId(e, i) << 2, (int) f32of(AMotionEvent_getX(e, i)) / zoom(b),
                                                                 (int) f32of(AMotionEvent_getY(e, i)) / zoom(b));
    }
    AInputQueue_finishEvent(b->queue, e, handled);
  }
}

/* the clipboard service, under a local frame the caller pops */
static void *clipboard(br *b, void *e) {
  void *const *t = *(void *const **) e;
  void *(*cls)(void *, void *) = t[31]; void *(*mid)(void *, void *, char const *, char const *) = t[33];
  void *(*callo)(void *, void *, void *, ...) = t[34]; void *(*str)(void *, char const *) = t[167];
  void *ac = b->a->clazz;
  return callo(e, ac, mid(e, cls(e, ac), "getSystemService", "(Ljava/lang/String;)Ljava/lang/Object;"), str(e, "clipboard"));
}

/* n bytes of utf-8 as the clipboard's text, through ClipData.newPlainText */
static void *jtext(void *, char const *, size_t);
static void copied(br *b, char const *s, size_t n) {
  void *e = b->env; if (!e || !b->a) return;
  void *const *t = *(void *const **) e;
  void *(*find)(void *, char const *) = t[6]; void (*clear)(void *) = t[17];
  int (*push)(void *, int) = t[19]; void *(*pop)(void *, void *) = t[20];
  void *(*cls)(void *, void *) = t[31]; void *(*mid)(void *, void *, char const *, char const *) = t[33];
  void (*callv)(void *, void *, void *, ...) = t[61];
  void *(*smid)(void *, void *, char const *, char const *) = t[113]; void *(*cso)(void *, void *, void *, ...) = t[114];
  void *(*str)(void *, char const *) = t[167];
  if (push(e, 16)) { clear(e); return; }
  void *cm = clipboard(b, e), *js = cm ? jtext(e, s, n) : 0;
  void *cd = js ? find(e, "android/content/ClipData") : 0;
  void *np = cd ? smid(e, cd, "newPlainText", "(Ljava/lang/CharSequence;Ljava/lang/CharSequence;)Landroid/content/ClipData;") : 0;
  void *clip = np ? cso(e, cd, np, str(e, "love"), js) : 0;
  void *set = clip ? mid(e, cls(e, cm), "setPrimaryClip", "(Landroid/content/ClipData;)V") : 0;
  if (set) callv(e, cm, set, clip);
  clear(e); pop(e, 0);
}

/* a selection from love: its length, then its bytes; one past 16M is read and let go */
static int copy(br *b, int fd) {
  unsigned char h[4];
  if (readall(fd, h, 4)) return -1;
  size_t n = h[0] | h[1] << 8 | h[2] << 16 | (size_t) h[3] << 24;
  char *s = n && n < 1 << 24 ? mmap(0, n, 3, 0x22, -1, 0) : 0;
  if (s == (void *) -1) s = 0;
  if (s) {
    if (readall(fd, s, n)) return munmap(s, n), -1;
    copied(b, s, n); munmap(s, n);
    return 0;
  }
  return drain(fd, n);
}

/* the clipboard's first item as text to love, ten bytes a record and an empty one to end,
   at most 64K and cut where a character begins: the socket holds it all without waiting */
static void paste(br *b) {
  enum { most = 1 << 16 };
  void *e = b->env; char *s = 0; int n = 0, got = 0;
  if (e && b->a) {
    void *const *t = *(void *const **) e;
    void (*clear)(void *) = t[17]; int (*push)(void *, int) = t[19]; void *(*pop)(void *, void *) = t[20];
    void *(*cls)(void *, void *) = t[31]; void *(*mid)(void *, void *, char const *, char const *) = t[33];
    void *(*callo)(void *, void *, void *, ...) = t[34]; int (*calli)(void *, void *, void *, ...) = t[49];
    void *(*str)(void *, char const *) = t[167]; int (*alen)(void *, void *) = t[171];
    void (*getb)(void *, void *, int, int, void *) = t[200];
    if (!push(e, 16)) {
      void *cm = clipboard(b, e);
      void *gp = cm ? mid(e, cls(e, cm), "getPrimaryClip", "()Landroid/content/ClipData;") : 0;
      void *cd = gp ? callo(e, cm, gp) : 0;
      void *gc = cd ? mid(e, cls(e, cd), "getItemCount", "()I") : 0;
      void *it = gc && calli(e, cd, gc) > 0 ? callo(e, cd, mid(e, cls(e, cd), "getItemAt", "(I)Landroid/content/ClipData$Item;"), 0) : 0;
      void *ct = it ? mid(e, cls(e, it), "coerceToText", "(Landroid/content/Context;)Ljava/lang/CharSequence;") : 0;
      void *cs = ct ? callo(e, it, ct, b->a->clazz) : 0;
      void *js = cs ? callo(e, cs, mid(e, cls(e, cs), "toString", "()Ljava/lang/String;")) : 0;
      void *gb = js ? mid(e, cls(e, js), "getBytes", "(Ljava/lang/String;)[B") : 0;
      void *ba = gb ? callo(e, js, gb, str(e, "UTF-8")) : 0;
      n = ba ? alen(e, ba) : 0;
      if (n > most) n = most;
      s = n ? mmap(0, (size_t) n, 3, 0x22, -1, 0) : 0;
      if (s == (void *) -1) s = 0, n = 0;
      if (s) getb(e, ba, 0, n, s), got = n;
      if (s && n == most) {
        while (n && (s[n - 1] & 0xc0) == 0x80) n--;
        if (n && (s[n - 1] & 0xc0) == 0xc0) n--;
      }
      clear(e); pop(e, 0);
    } else clear(e);
  }
  size_t rn = ((size_t) n + 9) / 10 * 12 + 12;
  unsigned char *r = mmap(0, rn, 3, 0x22, -1, 0);
  if (r == (void *) -1) r = 0;
  if (r) {
    for (int i = 0, k = 0; i < n; i += 10, k += 12) {
      r[k] = 'P'; r[k + 1] = (unsigned char) (n - i < 10 ? n - i : 10);
      for (int j = 0; j < r[k + 1]; j++) r[k + 2 + j] = (unsigned char) s[i + j];
    }
    r[rn - 12] = 'P';
    pthread_mutex_lock(b->mu);
    if (b->d->csock >= 0) writeall(b->d->csock, r, rn);
    pthread_mutex_unlock(b->mu);
    munmap(r, rn);
  }
  if (s) munmap(s, (size_t) got);
}

/* --- the framework's door: a session per connection on DATA/droid, ops run on the loop
   thread's env, each under a local frame, every call's exception answered and cleared */
typedef union { unsigned char z; signed char b; unsigned short c; short s; int i; long long j; float f; double d; void *l; } jvalue;
enum { REFS = 256, ARGS = 16 };
typedef struct { br *b; int fd; void *ref[REFS]; } sess;

/* a whole read, each piece waited on at most a second: a stalled client lets go */
static int readwait(int fd, void *p, size_t n) {
  char *c = p;
  while (n) {
    struct pollfd q = {fd, 1, 0};
    if (poll(&q, 1, 1000) != 1) return -1;
    ssize_t k = read(fd, c, n); if (k <= 0) return -1; c += k; n -= (size_t) k;
  }
  return 0;
}

static int thrown(void *e) { int (*check)(void *) = (*(void *const **) e)[228]; return check(e); }

/* n bytes of utf-8 as a String: new String(bytes, "UTF-8"), whole code points where
   NewStringUTF's modified utf-8 would not; under the caller's frame */
static void *jtext(void *e, char const *s, size_t n) {
  void *const *t = *(void *const **) e;
  void *(*find)(void *, char const *) = t[6]; void *(*newo)(void *, void *, void *, ...) = t[28];
  void *(*mid)(void *, void *, char const *, char const *) = t[33]; void *(*str)(void *, char const *) = t[167];
  void *(*bytes)(void *, int) = t[176]; void (*setb)(void *, void *, int, int, void const *) = t[208];
  void *ba = bytes(e, (int) n);
  if (!ba || thrown(e)) return 0;
  setb(e, ba, 0, (int) n, s);
  void *sc = find(e, "java/lang/String"), *ni = sc ? mid(e, sc, "<init>", "([BLjava/lang/String;)V") : 0;
  void *u = ni ? str(e, "UTF-8") : 0;
  return u && !thrown(e) ? newo(e, sc, ni, ba, u) : 0;
}

/* a reply: u32 n, then n bytes, a kind and its text; a client gone is no SIGPIPE */
static int sendall(int fd, void const *p, size_t n) {
  char const *c = p;
  while (n) { ssize_t k = send(fd, c, n, 0x4000); if (k <= 0) return -1; c += k; n -= (size_t) k; }   /* MSG_NOSIGNAL */
  return 0;
}
static void answer(int fd, int kind, char const *s, size_t n) {
  unsigned char h[5] = {(unsigned char) (n + 1), (unsigned char) ((n + 1) >> 8), (unsigned char) ((n + 1) >> 16), (unsigned char) ((n + 1) >> 24), (unsigned char) kind};
  if (!sendall(fd, h, 5)) sendall(fd, s, n);
}

/* a String's text to the client as utf-8, from its utf-16 */
static void say16(void *e, int fd, int kind, void *js) {
  void *const *t = *(void *const **) e;
  int (*len)(void *, void *) = t[164]; unsigned short const *(*chars)(void *, void *, void *) = t[165];
  void (*rel)(void *, void *, unsigned short const *) = t[166];
  int n = len(e, js); unsigned short const *u = chars(e, js, 0);
  size_t m = (size_t) n * 3 + 1, k = 0;
  unsigned char *o = u ? mmap(0, m, 3, 0x22, -1, 0) : 0;
  if (o == (void *) -1) o = 0;
  for (int i = 0; o && i < n; i++) {
    unsigned v = u[i];
    if (v >= 0xd800 && v < 0xdc00 && i + 1 < n && u[i + 1] >= 0xdc00 && u[i + 1] < 0xe000) v = 0x10000 + ((v - 0xd800) << 10) + (u[++i] - 0xdc00);
    if (v < 0x80) o[k++] = (unsigned char) v;
    else if (v < 0x800) o[k++] = (unsigned char) (0xc0 | v >> 6), o[k++] = (unsigned char) (0x80 | (v & 63));
    else if (v < 0x10000) o[k++] = (unsigned char) (0xe0 | v >> 12), o[k++] = (unsigned char) (0x80 | (v >> 6 & 63)), o[k++] = (unsigned char) (0x80 | (v & 63));
    else o[k++] = (unsigned char) (0xf0 | v >> 18), o[k++] = (unsigned char) (0x80 | (v >> 12 & 63)), o[k++] = (unsigned char) (0x80 | (v >> 6 & 63)), o[k++] = (unsigned char) (0x80 | (v & 63));
  }
  if (u) rel(e, js, u);
  answer(fd, o ? kind : 'e', o ? (char *) o : "no room", o ? k : 7);
  if (o) munmap(o, m);
}

/* the pending exception as 'x' and its toString, cleared; 0 when none */
static int caught(void *e, int fd) {
  void *const *t = *(void *const **) e;
  void *(*occ)(void *) = t[15]; void (*clear)(void *) = t[17];
  void *(*cls)(void *, void *) = t[31]; void *(*mid)(void *, void *, char const *, char const *) = t[33];
  void *(*callo)(void *, void *, void *, ...) = t[34];
  if (!thrown(e)) return 0;
  void *x = occ(e); clear(e);
  void *ts = x ? mid(e, cls(e, x), "toString", "()Ljava/lang/String;") : 0;
  void *js = ts && !thrown(e) ? callo(e, x, ts) : 0;
  if (js && !thrown(e)) say16(e, fd, 'x', js);
  else clear(e), answer(fd, 'x', "an exception", 12);
  return 1;
}

static long long num(char const *w, int *ok) {
  long long v = 0; int neg = *w == '-'; char const *p = w + neg;
  if (!*p) *ok = 0;
  for (; *p; p++) { if (*p < '0' || *p > '9') { *ok = 0; return 0; } v = v * 10 + (*p - '0'); }
  return neg ? -v : v;
}
fl64 strtod(char const *, char **);

/* a handle's word -> its ref, "" -> null; -1 a word that names none */
static int handle(sess *s, char const *w, void **r) {
  int ok = 1;
  if (!*w) { *r = 0; return 0; }
  long h = num(w, &ok);
  if (!ok || h < 0 || h >= REFS || !s->ref[h]) return -1;
  *r = s->ref[h]; return 0;
}

/* a handle that is a class, for the calls that take one */
static int isclass(void *e, void *o) {
  void *const *t = *(void *const **) e;
  void *(*find)(void *, char const *) = t[6]; unsigned char (*inst)(void *, void *, void *) = t[32];
  void *c = o ? find(e, "java/lang/Class") : 0;
  return c && !thrown(e) && inst(e, o, c);
}

/* the words after a sig as its parameters; the return's letter, or 0 for a bad one */
static int params(sess *s, char const *sig, char **w, int nw, jvalue *v) {
  char const *p = sig; int k = 0;
  if (*p++ != '(') return 0;
  while (*p && *p != ')') {
    if (k >= nw || k >= ARGS) return 0;
    char c = *p; int ok = 1;
    while (*p == '[') p++;
    if (*p == 'L') while (*p && *p != ';') p++;
    if (!*p) return 0;
    p++;
    if (c == 'L' || c == '[') { if (handle(s, w[k], &v[k].l)) return 0; }
    else if (c == 'F') v[k].f = (float) f64of(strtod(w[k], 0));
    else if (c == 'D') v[k].d = f64of(strtod(w[k], 0));
    else {
      long long n = num(w[k], &ok);
      if (c == 'Z') v[k].z = (unsigned char) (n != 0); else if (c == 'B') v[k].b = (signed char) n;
      else if (c == 'C') v[k].c = (unsigned short) n; else if (c == 'S') v[k].s = (short) n;
      else if (c == 'I') v[k].i = (int) n; else if (c == 'J') v[k].j = n; else return 0;
    }
    if (!ok) return 0;
    k++;
  }
  return *p == ')' && k == nw ? p[1] : 0;
}

/* an object kept: its handle, or null as 'z' */
static void keep(sess *s, void *e, void *o) {
  void *(*glob)(void *, void *) = (*(void *const **) e)[21];
  char n[16];
  if (!o) { answer(s->fd, 'z', "", 0); return; }
  for (int h = 0; h < REFS; h++)
    if (!s->ref[h]) { s->ref[h] = glob(e, o); answer(s->fd, 'h', n, (size_t) snprintf(n, sizeof n, "%d", h)); return; }
  answer(s->fd, 'e', "no handle free", 14);
}

/* a call's answer by its return letter: base is the Call<Object>MethodA slot, the rest follow by 3 */
static void call(sess *s, void *e, int ret, int stat, void *on, void *m, jvalue *v) {
  void *const *t = *(void *const **) e; int base = stat ? 116 : 36; char n[40]; size_t k = 0;
  if (ret == 'L' || ret == '[') { void *(*f)(void *, void *, void *, jvalue *) = t[base]; void *o = f(e, on, m, v); if (!caught(e, s->fd)) keep(s, e, o); return; }
  if (ret == 'Z') { unsigned char (*f)(void *, void *, void *, jvalue *) = t[base + 3]; long long r = f(e, on, m, v); k = (size_t) snprintf(n, sizeof n, "%lld", r); }
  else if (ret == 'B') { signed char (*f)(void *, void *, void *, jvalue *) = t[base + 6]; long long r = f(e, on, m, v); k = (size_t) snprintf(n, sizeof n, "%lld", r); }
  else if (ret == 'C') { unsigned short (*f)(void *, void *, void *, jvalue *) = t[base + 9]; long long r = f(e, on, m, v); k = (size_t) snprintf(n, sizeof n, "%lld", r); }
  else if (ret == 'S') { short (*f)(void *, void *, void *, jvalue *) = t[base + 12]; long long r = f(e, on, m, v); k = (size_t) snprintf(n, sizeof n, "%lld", r); }
  else if (ret == 'I') { int (*f)(void *, void *, void *, jvalue *) = t[base + 15]; long long r = f(e, on, m, v); k = (size_t) snprintf(n, sizeof n, "%lld", r); }
  else if (ret == 'J') { long long (*f)(void *, void *, void *, jvalue *) = t[base + 18]; long long r = f(e, on, m, v); k = (size_t) snprintf(n, sizeof n, "%lld", r); }
  else if (ret == 'F') { fl32 (*f)(void *, void *, void *, jvalue *) = t[base + 21]; double r = f32of(f(e, on, m, v)); k = (size_t) snprintf(n, sizeof n, "%.9g", r); }
  else if (ret == 'D') { fl64 (*f)(void *, void *, void *, jvalue *) = t[base + 24]; double r = f64of(f(e, on, m, v)); k = (size_t) snprintf(n, sizeof n, "%.17g", r); }
  else { void (*f)(void *, void *, void *, jvalue *) = t[base + 27]; f(e, on, m, v); }
  if (!caught(e, s->fd)) answer(s->fd, 'v', n, k);
}

/* a field's value by its type's letter: base is the Get<Object>Field slot, the rest follow by 1 */
static void field(sess *s, void *e, int ty, int stat, void *on, void *f) {
  void *const *t = *(void *const **) e; int base = stat ? 145 : 95; char n[40]; size_t k;
  if (ty == 'L' || ty == '[') { void *(*g)(void *, void *, void *) = t[base]; void *o = g(e, on, f); if (!caught(e, s->fd)) keep(s, e, o); return; }
  long long r = 0; double d = 0; int fl = 0;
  if (ty == 'Z') { unsigned char (*g)(void *, void *, void *) = t[base + 1]; r = g(e, on, f); }
  else if (ty == 'B') { signed char (*g)(void *, void *, void *) = t[base + 2]; r = g(e, on, f); }
  else if (ty == 'C') { unsigned short (*g)(void *, void *, void *) = t[base + 3]; r = g(e, on, f); }
  else if (ty == 'S') { short (*g)(void *, void *, void *) = t[base + 4]; r = g(e, on, f); }
  else if (ty == 'I') { int (*g)(void *, void *, void *) = t[base + 5]; r = g(e, on, f); }
  else if (ty == 'J') { long long (*g)(void *, void *, void *) = t[base + 6]; r = g(e, on, f); }
  else if (ty == 'F') { fl32 (*g)(void *, void *, void *) = t[base + 7]; d = f32of(g(e, on, f)); fl = 1; }
  else if (ty == 'D') { fl64 (*g)(void *, void *, void *) = t[base + 8]; d = f64of(g(e, on, f)); fl = 1; }
  else { answer(s->fd, 'e', "bad type", 8); return; }
  k = (size_t) (fl ? snprintf(n, sizeof n, "%.17g", d) : snprintf(n, sizeof n, "%lld", r));
  if (!caught(e, s->fd)) answer(s->fd, 'v', n, k);
}

/* one op, its record's words NUL-separated after the op's letter; it answers once */
static void op(sess *s, void *e, char *r, size_t n) {
  void *const *t = *(void *const **) e;
  void *(*find)(void *, char const *) = t[6]; void (*delg)(void *, void *) = t[22];
  void *(*newa)(void *, void *, void *, jvalue *) = t[30]; void *(*cls)(void *, void *) = t[31];
  void *(*mid)(void *, void *, char const *, char const *) = t[33]; void *(*callo)(void *, void *, void *, ...) = t[34];
  void *(*fid)(void *, void *, char const *, char const *) = t[94]; void *(*smid)(void *, void *, char const *, char const *) = t[113];
  void *(*sfid)(void *, void *, char const *, char const *) = t[144];
  char *w[ARGS + 4]; int nw = 0; jvalue v[ARGS]; void *o = 0;
  char k = n ? r[0] : 0;
  if (k == 's') { void *j = jtext(e, r + 1, n - 1); if (!caught(e, s->fd)) keep(s, e, j); return; }
  r[n] = 0;
  if ((k == 'a' || k == 'l') && !s->b->a) { answer(s->fd, 'e', "no activity", 11); return; }
  for (size_t i = 1, w0 = 1; n > 1 && i <= n && nw < ARGS + 4; i++)   /* "" a word too, the last one as well */
    if (!r[i]) w[nw++] = r + w0, w0 = i + 1;
  if (k == 'a') keep(s, e, s->b->a->clazz);
  else if (k == 'c' && nw == 1) { o = find(e, w[0]); if (!caught(e, s->fd)) keep(s, e, o); }
  else if (k == 'l' && nw == 1) {                 /* by the app's loader: what FindClass's boot loader can't see */
    void *ac = s->b->a->clazz, *gl = mid(e, cls(e, ac), "getClassLoader", "()Ljava/lang/ClassLoader;");
    void *ld = gl ? callo(e, ac, gl) : 0, *lc = ld && !thrown(e) ? mid(e, cls(e, ld), "loadClass", "(Ljava/lang/String;)Ljava/lang/Class;") : 0;
    size_t m = 0; while (w[0][m]) m++;
    void *nm = lc && !thrown(e) ? jtext(e, w[0], m) : 0;
    o = nm && !thrown(e) ? callo(e, ld, lc, nm) : 0;
    if (!caught(e, s->fd)) keep(s, e, o);
  }
  else if (k == 't' && nw == 1) {
    if (handle(s, w[0], &o) || !o) { answer(s->fd, 'e', "no such handle", 14); return; }
    void *ts = mid(e, cls(e, o), "toString", "()Ljava/lang/String;"), *js = ts && !thrown(e) ? callo(e, o, ts) : 0;
    if (!caught(e, s->fd)) { if (js) say16(e, s->fd, 't', js); else answer(s->fd, 'z', "", 0); }
  }
  else if (k == 'd' && nw == 1) {
    int ok = 1; long h = num(w[0], &ok);
    if (ok && h >= 0 && h < REFS && s->ref[h]) delg(e, s->ref[h]), s->ref[h] = 0, answer(s->fd, 'v', "", 0);
    else answer(s->fd, 'e', "no such handle", 14);
  }
  else if ((k == 'm' || k == 'k') && nw >= 3) {
    int ret = handle(s, w[0], &o) || !o || (k == 'k' && !isclass(e, o)) ? 0 : params(s, w[2], w + 3, nw - 3, v);
    if (!ret) { answer(s->fd, 'e', "bad handle, sig or arguments", 28); return; }
    void *m = k == 'm' ? mid(e, cls(e, o), w[1], w[2]) : smid(e, o, w[1], w[2]);
    if (!caught(e, s->fd)) call(s, e, ret, k == 'k', o, m, v);
  }
  else if (k == 'n' && nw >= 2) {
    int ret = handle(s, w[0], &o) || !o || !isclass(e, o) ? 0 : params(s, w[1], w + 2, nw - 2, v);
    if (ret != 'V') { answer(s->fd, 'e', "bad handle, sig or arguments", 28); return; }
    void *m = mid(e, o, "<init>", w[1]), *x = 0;
    if (!caught(e, s->fd)) { x = newa(e, o, m, v); if (!caught(e, s->fd)) keep(s, e, x); }
  }
  else if ((k == 'g' || k == 'f') && nw == 3) {
    if (handle(s, w[0], &o) || !o || (k == 'f' && !isclass(e, o))) { answer(s->fd, 'e', "no such handle, or no class", 27); return; }
    void *f = k == 'g' ? fid(e, cls(e, o), w[1], w[2]) : sfid(e, o, w[1], w[2]);
    if (!caught(e, s->fd)) field(s, e, w[2][0], k == 'f', o, f);
  }
  else answer(s->fd, 'e', "bad op", 6);
}

/* a session's records until it hangs up: u32 n, then n bytes */
static int sessop(sess *s) {
  void *e = s->b->env; unsigned char h[4];
  if (!e || readwait(s->fd, h, 4)) return -1;
  size_t n = h[0] | h[1] << 8 | h[2] << 16 | (size_t) h[3] << 24;
  if (n > 1 << 20) return -1;
  char *r = mmap(0, n + 1, 3, 0x22, -1, 0);
  if (r == (void *) -1) return -1;
  int bad = readwait(s->fd, r, n);
  int (*push)(void *, int) = (*(void *const **) e)[19]; void *(*pop)(void *, void *) = (*(void *const **) e)[20];
  void (*clear)(void *) = (*(void *const **) e)[17];
  if (!bad && !push(e, 32)) { op(s, e, r, n); clear(e); pop(e, 0); }   /* answered: what is left pending only goes */
  else if (!bad && !caught(e, s->fd)) answer(s->fd, 'e', "no frame", 8);
  munmap(r, n + 1);
  return bad;
}

static void sessend(sess *s) {
  void *e = s->b->env;
  ALooper_removeFd(s->b->looper, s->fd); close(s->fd);
  for (int h = 0; e && h < REFS; h++) if (s->ref[h]) ((void (*)(void *, void *)) (*(void *const **) e)[22])(e, s->ref[h]);
  munmap(s, sizeof *s);
}

static int prefix(char const *s, char const *p) { while (*p) if (*s++ != *p++) return 0; return 1; }

/* love's stdout and stderr, a line at a time, to logcat; a first run's line starts its notice */
static int logs(br *b) {
  ssize_t k = read(b->logfd, b->line + b->nline, sizeof b->line - 1 - (size_t) b->nline);
  if (k == 0) return -1;                       /* its end; a read that would wait is a stale wake */
  if (k < 0) return 0;
  b->nline += (int) k;
  int s = 0;
  for (int i = 0; i < b->nline; i++)
    if (b->line[i] == '\n') { b->line[i] = 0; LOG(b->line + s); b->baking |= prefix(b->line + s, "love: first run"); s = i + 1; }
  if (s == 0 && b->nline == (int) sizeof b->line - 1) b->line[b->nline] = 0, LOG(b->line), s = b->nline;
  for (int i = s; i < b->nline; i++) b->line[i - s] = b->line[i];
  b->nline -= s;
  return 0;
}

/* one horn: the rate, then frames into an AAudio stream until love closes it */
static void *play(void *p) {
  int fd = (int) (long) p; unsigned char r[4]; void *bd = 0, *st = 0; short buf[2048];
  if (!readall(fd, r, 4) && !AAudio_createStreamBuilder(&bd)) {
    AAudioStreamBuilder_setSampleRate(bd, r[0] | r[1] << 8 | r[2] << 16);
    AAudioStreamBuilder_setChannelCount(bd, 2); AAudioStreamBuilder_setFormat(bd, 1);   /* i16 */
    AAudioStreamBuilder_setPerformanceMode(bd, 12);                                     /* low latency */
    if (!AAudioStreamBuilder_openStream(bd, &st) && !AAudioStream_requestStart(st)) {
      ssize_t k, have = 0;
      while ((k = read(fd, (char *) buf + have, sizeof buf - (size_t) have)) > 0) {
        have += k;
        int fr = (int) (have / 4);
        if (fr) AAudioStream_write(st, buf, fr, 1000000000L);
        for (ssize_t i = fr * 4; i < have; i++) ((char *) buf)[i - fr * 4] = ((char *) buf)[i];
        have -= fr * 4;
      }
    }
  }
  if (st) AAudioStream_close(st);
  if (bd) AAudioStreamBuilder_delete(bd);
  close(fd);
  return 0;
}

/* one ear: the rate and channels, the mic granted, then an AAudio input stream's frames until
   love hangs up -- its socket readable, since love says nothing after the rate. a stream
   refused is asked again each half second; out of sight the mic is let go, and taken again
   on the way back */
typedef struct { br *b; int fd; } ear;
static int hung(int fd) { struct pollfd q = {fd, 1, 0}; return poll(&q, 1, 0) != 0; }
/* the mic's grant, waited for: the main thread poked each half second until it answers */
static int granted(br *b, int fd) {
  if (__atomic_load_n(&b->mic, 2)) return 1;
  pthread_mutex_lock(b->mik);
  int g = b->micgen; b->earwait++;
  pthread_mutex_unlock(b->mik);
  for (int i = 0, ok, same; ; i++) {
    if (i % 10 == 0) write(b->micp[1], "m", 1);
    usleep(50000);
    int gone = hung(fd);
    pthread_mutex_lock(b->mik);
    same = b->micgen == g; ok = b->micok;
    if (same && gone) b->earwait--;
    pthread_mutex_unlock(b->mik);
    if (!same || gone) return !same && ok && !gone;
  }
}
static void *hear(void *p) {
  ear *h = p; br *b = h->b; int fd = h->fd; unsigned char r[4]; void *bd = 0, *st = 0; short buf[2048];
  munmap(h, sizeof *h);
  void (*preset)(void *, int) = (void (*)(void *, int)) dlsym(0, "AAudioStreamBuilder_setInputPreset");
  int rate = 0, ch = 1;
  if (!readall(fd, r, 4)) rate = r[0] | r[1] << 8 | r[2] << 16, ch = r[3] == 2 ? 2 : 1;
  if (rate && !granted(b, fd)) rate = 0;
  while (rate && !hung(fd)) {
    if (!__atomic_load_n(&b->up, 2)) { usleep(100000); continue; }
    if (!AAudio_createStreamBuilder(&bd)) {
      AAudioStreamBuilder_setDirection(bd, 1);                                  /* input */
      AAudioStreamBuilder_setSampleRate(bd, rate); AAudioStreamBuilder_setChannelCount(bd, ch);
      AAudioStreamBuilder_setFormat(bd, 1); AAudioStreamBuilder_setPerformanceMode(bd, 12);
      if (preset) preset(bd, 9);                                                /* unprocessed: no gain riding */
      if (AAudioStreamBuilder_openStream(bd, &st) || AAudioStream_requestStart(st)) { if (st) AAudioStream_close(st); st = 0; }
      AAudioStreamBuilder_delete(bd);
    }
    if (!st) { usleep(500000); continue; }
    for (int n; __atomic_load_n(&b->up, 2) && (n = AAudioStream_read(st, buf, (int) (sizeof buf / 2) / ch, 100000000LL)) >= 0; )
      if (n ? send(fd, buf, (size_t) n * 2 * (size_t) ch, 0x4000) < 0 : hung(fd)) { rate = 0; break; }   /* MSG_NOSIGNAL */
    AAudioStream_close(st); st = 0;
  }
  close(fd);
  __atomic_fetch_sub(&b->ears, 1, 3);   /* the last touch of b: destroy waits on it */
  return 0;
}

/* a gpu session: the window its glhelp draws on, while its love (the peer of the gpu socket and of
   the deck's top) has the screen; the lock held from a take to its give */
typedef struct { br *b; int fd, pid; } gses;
static int peer(int fd) {
  int u[3] = {0, 0, 0}; unsigned n = sizeof u;   /* struct ucred: pid, uid, gid */
  return fd >= 0 && !getsockopt(fd, 1, 17, u, &n) ? u[0] : -1;   /* SOL_SOCKET, SO_PEERCRED */
}
/* the window off the cpu, which a lock left connected, so egl may: perform's api disconnect.
   the ndk has no call for it; the window's own table does, past its base and fields */
struct anw { int magic, ver; void *res[4], *ref[2];      /* android_native_base_t */
  unsigned flags; int lo, hi; float xd, yd; long oem[4];
  void *swap, *deq, *lock, *que, *query; int (*perform)(void *, int, ...); };
_Static_assert(__builtin_offsetof(struct anw, perform) == (sizeof(void *) == 8 ? 152 : 88), "the window's table");
static void uncpu(void *w) {
  struct anw *a = w;
  if (a->magic == ('_' << 24 | 'w' << 16 | 'n' << 8 | 'd')) a->perform(w, 14, 2);   /* NATIVE_WINDOW_API_DISCONNECT, _CPU */
}
/* the window the cpu's again, its love told to draw all of it. the lock held */
static void regive(br *b) {
  b->gl = 0; b->lost = 0; b->bare = 1;
  if (b->win) ANativeWindow_setBuffersGeometry(b->win, 0, 0, 1);
  paint(b);
}
/* op 0 takes the window for a picture w wide, or 0, the lock held until op 1 gives it; op 2: the
   session's gl gone */
static void *gpuwin(void *p, int op, int w, int h) {
  (void) h;
  gses *g = p; br *b = g->b;
  if (op == 1) {
    int lost = b->lost; if (lost) regive(b);
    pthread_mutex_unlock(b->mu);
    if (lost && b->ww) sized(b);
    return 0;
  }
  pthread_mutex_lock(b->mu);
  if (op == 2) {
    int had = b->gl == g; if (had) regive(b);
    pthread_mutex_unlock(b->mu);
    if (had && b->ww) sized(b);
    return 0;
  }
  int top = b->win && __atomic_load_n(&b->up, 2) && peer(b->d->csock) == g->pid;
  if (top && b->gl != g) b->gl = g, uncpu(b->win);
  if (top) b->gw = w;
  else if (!top && b->gl == g) b->lost = 1;   /* its surface goes before the give */
  return top ? b->win : 0;
}
static void *gpu(void *p) {
  gses *g = p;
  glhelp_serve(g->fd, gpuwin, g);
  close(g->fd); munmap(g, sizeof *g);
  return 0;
}

static void face(br *b, deck *d, char *p, size_t n) {
  int i = (int) (d - b->decks);
  if (i) snprintf(p, n, "%s.%d", b->sock, i); else snprintf(p, n, "%s", b->sock);
}
static int covered(deck *d, int fd) {
  for (int i = 0; i < d->nunder; i++) if (d->under[i] == fd) return i;
  return -1;
}
static deck *owner(br *b, int fd) {
  for (int i = 0; i < NDECK; i++)
    if (b->decks[i].csock == fd || covered(b->decks + i, fd) >= 0) return b->decks + i;
  return 0;
}

/* a client gone: the one under it has the top again. answers 0 when it was love, at the
   bottom, and every window it started goes with it */
static int leave(br *b, deck *d, int fd) {
  int i = covered(d, fd), bottom = i == 0 || (i < 0 && !d->nunder), top = i < 0, typing = d->typing, shown = d == b->d;
  ALooper_removeFd(b->looper, fd);
  pthread_mutex_lock(b->mu);
  close(fd);
  if (bottom) {
    for (int j = 1; j < d->nunder; j++) ALooper_removeFd(b->looper, d->under[j]), close(d->under[j]);
    if (i == 0) ALooper_removeFd(b->looper, d->csock), close(d->csock);
    d->nunder = 0; d->csock = -1;
  } else if (top) {
    typing = d->utyping[--d->nunder]; d->csock = d->under[d->nunder]; if (shown) blank(b);
  } else {
    for (d->nunder--; i < d->nunder; i++) d->under[i] = d->under[i + 1], d->utyping[i] = d->utyping[i + 1];
  }
  pthread_mutex_unlock(b->mu);
  if (bottom) return 0;
  if (top && shown) {
    if (typing != d->typing) keyboard(b, b->env, d->typing = typing);
    b->bare = 1;
    if (b->ww) sized(b);
  } else if (top) d->typing = typing;
  return 1;
}

/* deck n on the screen, told its pixels are gone */
static void turn(br *b, deck *n) {
  if (n == b->d) return;
  int was = b->d->typing;
  pthread_mutex_lock(b->mu);
  b->d = n; blank(b);
  pthread_mutex_unlock(b->mu);
  if (n->typing != was) keyboard(b, b->env, n->typing);   /* up is a toggle */
  b->bare = 1;
  if (b->ww) sized(b);
}

static void spawn(br *b, deck *d);

/* a deck's own socket, face for the first, and its love */
static void deckup(br *b, deck *d) {
  char p[640];
  face(b, d, p, sizeof p);
  struct sockaddr_un u = {1}; snprintf(u.path, sizeof u.path, "%s", p);
  unlink(p);
  d->lsock = socket(1, 1 | O_CLOEXEC, 0);
  bind(d->lsock, &u, sizeof u); listen(d->lsock, 1);
  if (b->looper) ALooper_addFd(b->looper, d->lsock, LISTEN, 1, 0, d);
  spawn(b, d);
}

/* a deck's love ended: the next has the screen and this one goes, or it was the last and starts
   again, as a page boots its line */
static void over(br *b, deck *d) {
  if (d->pid > 0) waitpid(d->pid, 0, 0);
  d->pid = 0;
  deck *n = 0;
  for (int i = 0; i < NDECK && !n; i++) if (b->decks[i].pid > 0) n = b->decks + i;
  if (!n && !b->a) _exit(0);
  if (!n) { spawn(b, d); return; }
  char p[640];
  ALooper_removeFd(b->looper, d->lsock); close(d->lsock); d->lsock = -1;
  face(b, d, p, sizeof p); unlink(p);
  if (d == b->d) turn(b, n);
}

static void *loop(void *p) {
  br *b = p;
  void *const *vt = *(void *const **) b->vm;
  int (*attach)(void *, void **, void *) = vt[4]; int (*detach)(void *) = vt[5];
  if (attach(b->vm, &b->env, 0)) b->env = 0;
  b->looper = ALooper_prepare(1);
  ALooper_addFd(b->looper, b->d->lsock, LISTEN, 1, 0, b->d);
  ALooper_addFd(b->looper, b->logfd, LOG, 1, 0, 0);
  ALooper_addFd(b->looper, b->hsock, HORN, 1, 0, 0);
  ALooper_addFd(b->looper, b->esock, EAR, 1, 0, 0);
  ALooper_addFd(b->looper, b->dsock, DROID, 1, 0, 0);
  ALooper_addFd(b->looper, b->gsock, GPU, 1, 0, 0);
  if (b->queue) AInputQueue_attachLooper(b->queue, b->looper, INPUT, 0, 0);
  while (!b->quit) {
    int fd, ev; void *d;
    int id = ALooper_pollOnce(__atomic_load_n(&b->a, 2) && (b->baking || b->d->typing || b->shown) ? 200 : -1, &fd, &ev, &d);   /* until a keyboard told to go has gone */
    pthread_mutex_lock(b->act);                /* the activity stays through what this does */
    if (b->d->typing || b->shown) insets(b);
    if (b->baking) { pthread_mutex_lock(b->mu); b->tick++; paint(b); pthread_mutex_unlock(b->mu); }
    if (id == LISTEN) {
      deck *l = d;
      int c = accept4(l->lsock, 0, 0, O_CLOEXEC);
      if (c >= 0 && (l->csock < 0 || l->nunder < 3)) {
        pthread_mutex_lock(b->mu);
        if (l->csock >= 0) l->under[l->nunder] = l->csock, l->utyping[l->nunder++] = l->typing;
        l->csock = c; b->baking = 0; if (l == b->d) blank(b);
        pthread_mutex_unlock(b->mu);
        ALooper_addFd(b->looper, c, CONN, 1, 0, 0);
        if (l == b->d && b->ww) sized(b);
        else if (b->ww) rec(c, 'S', b->shown, b->ww, vis(b));
      } else if (c >= 0) close(c);
    } else if (id == CONN && owner(b, fd)) {   /* a client closed in this batch is passed over */
      deck *o = owner(b, fd);
      unsigned char k, on;
      int bad = readall(fd, &k, 1);
      if (!bad && k == 'I') {
        bad = readall(fd, &on, 1);
        if (!bad && fd == o->csock) { if (o == b->d && on != o->typing) keyboard(b, b->env, on); o->typing = on; }   /* up is a toggle */
        else if (!bad) o->utyping[covered(o, fd)] = on;
      } else if (!bad && k == 'B') {
        bad = readall(fd, &on, 1);
        if (!bad && fd == (o->nunder ? o->under[0] : o->csock)) o->back = on;
      } else if (!bad && k == 'C') bad = copy(b, fd);
      else if (!bad && k == 'V') { if (fd == b->d->csock) paste(b); }
      else if (!bad && k == 'D') {
        for (int i = 0; i < NDECK; i++) if (b->decks[i].pid > 0) rec(fd, 'D', i, b->decks[i].pid, b->decks + i == b->d);
        rec(fd, 'D', 255, 0, 0);
      } else if (!bad && k == 'G') {
        bad = readall(fd, &on, 1);
        if (!bad && on == 255) {
          for (int i = 0; i < NDECK; i++) if (b->decks[i].pid <= 0) { b->decks[i].typing = b->d->typing; deckup(b, b->decks + i); turn(b, b->decks + i); break; }
        } else if (!bad && on < NDECK && b->decks[on].pid > 0) turn(b, b->decks + on);
      }
      else if (!bad) bad = k != 'F' || frame(b, fd);
      if (bad && !leave(b, o, fd)) over(b, o);
    } else if (id == HORN) {
      long t; int c = accept4(b->hsock, 0, 0, O_CLOEXEC);
      if (c >= 0 && !pthread_create(&t, 0, play, (void *) (long) c)) pthread_detach(t);
      else if (c >= 0) close(c);
    } else if (id == EAR) {
      long t; int c = accept4(b->esock, 0, 0, O_CLOEXEC);
      if (c >= 0) {
        ear *h = mmap(0, sizeof *h, 3, 0x22, -1, 0);
        h->b = b; h->fd = c; __atomic_fetch_add(&b->ears, 1, 3);
        if (!pthread_create(&t, 0, hear, h)) pthread_detach(t);
        else munmap(h, sizeof *h), close(c), __atomic_fetch_sub(&b->ears, 1, 3);
      }
    } else if (id == DROID) {
      int c = accept4(b->dsock, 0, 0, O_CLOEXEC);
      sess *s = c >= 0 ? mmap(0, sizeof(sess), 3, 0x22, -1, 0) : 0;
      if (s && s != (void *) -1) s->b = b, s->fd = c, ALooper_addFd(b->looper, c, SESS, 1, 0, s);
      else if (c >= 0) close(c);
    } else if (id == GPU) {
      long t; int c = accept4(b->gsock, 0, 0, O_CLOEXEC);
      gses *g = c >= 0 ? mmap(0, sizeof(gses), 3, 0x22, -1, 0) : 0;
      if (g && g != (void *) -1) {
        g->b = b; g->fd = c; g->pid = peer(c);
        if (pthread_create(&t, 0, gpu, g)) close(c), munmap(g, sizeof *g); else pthread_detach(t);
      } else if (c >= 0) close(c);
    } else if (id == SESS) {
      if (sessop(d)) sessend(d);
    } else if (id == LOG) {
      if (logs(b)) ALooper_removeFd(b->looper, b->logfd);
    } else if (id == INPUT) input(b);
    pthread_mutex_unlock(b->act);
  }
  if (b->env) {
    void (*delg)(void *, void *) = (*(void *const **) b->env)[22];
    if (b->kcm) delg(b->env, b->kcm);
    detach(b->vm);
  }
  return 0;
}

static void spawn(br *b, deck *d) {
  char *av[32], exe[600], *ev[64], img[640], home[600], tmp[600], fc[640], sk[640], horn[640], ear[640], droid[640], bin[620], path[1400], gh[640], gf[640];
  char const *s = b->argv; long n = b->nargv;
  snprintf(exe, sizeof exe, "%s/liblove.so", b->dir);
  int k = 0; av[k++] = "love";
  for (long i = 0; i < n && k < 31; ) { av[k++] = (char *) s + i; while (i < n && s[i]) i++; i++; }
  av[k] = 0;
  snprintf(home, sizeof home, "HOME=%s", b->data); snprintf(tmp, sizeof tmp, "TMPDIR=%s", b->data);
  face(b, d, sk, sizeof sk); snprintf(fc, sizeof fc, "LOVE_FACE=%s", sk); snprintf(horn, sizeof horn, "HORN=sock:%s", b->horn);
  snprintf(ear, sizeof ear, "HORN_IN=sock:%s", b->ear); snprintf(droid, sizeof droid, "LOVE_DROID=%s", b->droid);
  unsigned h = 2166136261u;                    /* one image per install: its name is the lib dir's, the others go */
  for (char const *c = b->dir; *c; c++) h = (h ^ (unsigned char) *c) * 16777619u;
  char me[32]; snprintf(me, sizeof me, "love-%08x.image", h);
  snprintf(img, sizeof img, "LOVE_IMAGE=%s/%s", b->data, me);
  void *dd = opendir(b->data);
  for (struct dirent *de; dd && (de = readdir(dd)); ) {
    int n = 0; while (de->name[n]) n++;
    snprintf(path, sizeof path, "%s/%s", b->data, de->name);
    if (n > 11 && prefix(de->name, "love-") && prefix(de->name + n - 6, ".image") && !prefix(de->name, me)) unlink(path); }
  if (dd) closedir(dd);
  snprintf(bin, sizeof bin, "%s/.love", b->data); mkdir(bin, 0700);   /* the nest, else nothing is kept until a shell makes it */
  snprintf(bin, sizeof bin, "%s/bin", b->data); mkdir(bin, 0700);
  void *bd = opendir(bin);                     /* DATA/bin is the bridge's: every link goes, then names[]'s */
  for (struct dirent *de; bd && (de = readdir(bd)); )
    if (de->type == 10) snprintf(path, sizeof path, "%s/%s", bin, de->name), unlink(path);   /* DT_LNK */
  if (bd) closedir(bd);
  static char const *const names[] = { "love", "open" };
  for (unsigned i = 0; i < sizeof names / sizeof *names; i++) {
    snprintf(bin, sizeof bin, "%s/bin/%s", b->data, names[i]); symlink(exe, bin); }   /* its dir moves per install */
  char const *pp = getenv("PATH");
  snprintf(path, sizeof path, "PATH=%s/bin:%s", b->data, pp ? pp : "/system/bin:/system/xbin:/vendor/bin");
  snprintf(gh, sizeof gh, "LOVE_GLHELP=%s/libglhelp.so", b->dir);   /* the gpu's helper, run from where the app may exec */
  snprintf(gf, sizeof gf, "LOVE_GPU_FACE=%s", b->gpu);
  ev[0] = home; ev[1] = tmp; ev[2] = fc; ev[3] = horn; ev[4] = ear; ev[5] = path; ev[6] = droid; ev[7] = img; ev[8] = gh; ev[9] = gf;
  int e = 10;                                   /* then the app's own, but for the ones set here */
  static char const *const ours[] = { "HOME=", "TMPDIR=", "LOVE_FACE=", "HORN=", "HORN_IN=", "PATH=", "LOVE_DROID=", "LOVE_IMAGE=", "LOVE_GLHELP=", "LOVE_GPU_FACE=" };
  char ***envp = dlsym(0, "environ");          /* RTLD_DEFAULT: a data import moon's -shared cannot lay */
  for (char **v = envp ? *envp : 0; v && *v && e < 63; v++) {
    int mine = 0;
    for (unsigned i = 0; i < sizeof ours / sizeof *ours; i++) {
      char const *o = ours[i], *t = *v;
      while (*o && *o == *t) o++, t++;
      if (!*o) mine = 1; }
    if (!mine) ev[e++] = *v; }
  ev[e] = 0;
  d->back = 0;
  d->pid = fork();
  if (!d->pid) { dup2(b->logw, 1); dup2(b->logw, 2); chdir(b->data); execve(exe, av, ev); _exit(127); }
}

/* assets/app into the data directory, fresh each start */
static void lay(br *b) {
  void *d = AAssetManager_openDir(b->a->assetManager, "app");
  char const *f; char src[600], dst[600];
  while (d && (f = AAssetDir_getNextFileName(d))) {
    snprintf(src, sizeof src, "app/%s", f); snprintf(dst, sizeof dst, "%s/%s", b->data, f);
    void *a = AAssetManager_open(b->a->assetManager, src, 3);
    if (!a) continue;
    int fd = open(dst, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    if (fd >= 0) write(fd, AAsset_getBuffer(a), (size_t) AAsset_getLength(a)), close(fd);
    AAsset_close(a);
  }
  if (d) AAssetDir_close(d);
}

static br *me(void *a) { return ((ANativeActivity *) a)->instance; }

/* assets/perms but the mic's (how 0), or the mic's alone (1), asked of the user where not granted
   yet: checkSelfPermission each, then one requestPermissions with the rest, through JNIEnv's
   table. 2 checks the mic's and asks nothing. answers how many are not granted, -1 none listed */
static int same(char const *a, char const *b) { while (*a && *a == *b) a++, b++; return *a == *b; }
static int perms(ANativeActivity *a, int how) {
  void *as = AAssetManager_open(a->assetManager, "perms", 3);
  if (!as) return -1;
  char const *s = AAsset_getBuffer(as), *want[8]; long n = AAsset_getLength(as); int k = 0, seen = 0;
  void *e = a->env; void *const *t = *(void *const **) e;
  void *(*find)(void *, char const *) = t[6]; void (*clear)(void *) = t[17];
  int (*push)(void *, int) = t[19]; void *(*pop)(void *, void *) = t[20];
  void *(*cls)(void *, void *) = t[31]; void *(*mid)(void *, void *, char const *, char const *) = t[33];
  int (*calli)(void *, void *, void *, ...) = t[49]; void (*callv)(void *, void *, void *, ...) = t[61];
  void *(*str)(void *, char const *) = t[167];
  void *(*arr)(void *, int, void *, void *) = t[172]; void (*seta)(void *, void *, int, void *) = t[174];
  if (!push(e, 16)) {
    void *ac = a->clazz, *ck = mid(e, cls(e, ac), "checkSelfPermission", "(Ljava/lang/String;)I");
    if (!ck) clear(e);                    /* a failed lookup leaves NoSuchMethodError pending */
    for (long i = 0; s && ck && i < n && k < 8; i++) {
      char const *p = s + i;
      while (i < n && s[i]) i++;
      if (!*p || !same(p, "android.permission.RECORD_AUDIO") == !!how) continue;
      seen = 1;
      if (calli(e, ac, ck, str(e, p))) want[k++] = p;
    }
    void *sc = k && how < 2 ? find(e, "java/lang/String") : 0, *v = sc ? arr(e, k, sc, 0) : 0;
    if (k && how < 2 && !sc) clear(e);
    for (int i = 0; v && i < k; i++) seta(e, v, i, str(e, want[i]));
    void *rq = v ? mid(e, cls(e, ac), "requestPermissions", "([Ljava/lang/String;I)V") : 0;
    if (rq) callv(e, ac, rq, v, 1); else clear(e);
    clear(e); pop(e, 0);
  } else clear(e);
  AAsset_close(as);
  return seen ? k : -1;
}

/* the mic, on the main thread. the ears waiting answered */
static void mican(br *b, int ok) {
  pthread_mutex_lock(b->mik);
  if (ok) __atomic_store_n(&b->mic, 1, 3);
  b->ask = 0; b->micok = ok; b->micgen++; b->earwait = 0;
  pthread_mutex_unlock(b->mik);
}
static long now(void) { struct { long s, n; } t = {0, 0}; clock_gettime(1, (struct timespec *) &t); return t.s; }
/* an ear's poke: the dialog put up, or, where none came over us in a while, what android says.
   with no activity in sight there is no one to ask */
static int micpoke(int fd, int ev, void *p) {
  br *b = p; char c[64];
  (void) ev;
  while (read(fd, c, sizeof c) > 0) ;
  if (b->ask) { if (b->ask == 1 && now() - b->askt > 2) mican(b, b->a && !perms(b->a, 2)); return 1; }
  pthread_mutex_lock(b->mik); int w = b->earwait; pthread_mutex_unlock(b->mik);
  if (!w || (b->a && __atomic_load_n(&b->up, 2) && !b->resumed)) return 1;   /* under another dialog: the next poke */
  int n = b->a && __atomic_load_n(&b->up, 2) ? perms(b->a, 1) : b->a ? perms(b->a, 2) : -1;
  if (n > 0 && __atomic_load_n(&b->up, 2)) b->ask = 1, b->askt = now(); else mican(b, !n);
  return 1;
}
/* the dialog covers us; in front again, it is answered or gone */
static void pause(void *a) { br *b = me(a); if (b->a != a) return; b->resumed = 0; if (b->ask) b->ask = 2; }
static void resume(void *a) { br *b = me(a); if (b->a != a) return; b->resumed = 1; if (b->ask == 2) mican(b, !perms(a, 2)); }


/* the whole screen: getWindow().getDecorView().setSystemUiVisibility(immersive sticky,
   the bars hidden, laid out under them), through JNIEnv's table -- the spec fixes the slots */
static void immersive(ANativeActivity *a) {
  void *e = a->env; void *const *t = *(void *const **) e;
  void *(*cls)(void *, void *) = t[31];
  void *(*mid)(void *, void *, char const *, char const *) = t[33];
  void *(*callo)(void *, void *, void *, ...) = t[34];
  void (*callv)(void *, void *, void *, ...) = t[61];
  void (*clear)(void *) = t[17];
  void *w = callo(e, a->clazz, mid(e, cls(e, a->clazz), "getWindow", "()Landroid/view/Window;"));
  void *v = w ? callo(e, w, mid(e, cls(e, w), "getDecorView", "()Landroid/view/View;")) : 0;
  if (v) callv(e, v, mid(e, cls(e, v), "setSystemUiVisibility", "(I)V"), 0x1000 | 0x400 | 0x200 | 0x100 | 0x4 | 0x2);
  clear(e);
}
static void focus(void *a, int has) {
  br *b = me(a);
  if (has) immersive(a);
  if (has && b->d->typing && !b->shown) keyboard(b, ((ANativeActivity *) a)->env, 1);   /* an ask before focus is lost */
}
static void created(void *a, void *w) {
  br *b = me(a);
  ANativeWindow_setBuffersGeometry(w, 0, 0, 1);
  pthread_mutex_lock(b->mu);
  b->win = w; b->ww = ANativeWindow_getWidth(w); b->wh = ANativeWindow_getHeight(w);
  paint(b);
  pthread_mutex_unlock(b->mu);
  sized(b);
}

static void gone(void *a, void *w) {
  br *b = me(a);
  pthread_mutex_lock(b->mu); if (b->win == w) b->win = 0; pthread_mutex_unlock(b->mu);
}
static void qin(void *a, void *q) {
  br *b = me(a); b->queue = q;
  if (b->looper) AInputQueue_attachLooper(q, b->looper, INPUT, 0, 0);
}
static void qout(void *a, void *q) {
  br *b = me(a); AInputQueue_detachLooper(q); if (b->queue == q) b->queue = 0;
}
static void start(void *a) { __atomic_store_n(&me(a)->up, 1, 3); }
static void stop(void *a) {
  br *b = me(a);
  if (b->a != a) return;
  __atomic_store_n(&b->up, 0, 3);          /* a dialog left up by home is there on the way back: its ears wait */
}
static void destroy(void *a) {
  br *b = me(a);
  if (b->stay) {                               /* the decks run on; an old activity's end, one taken over, is nothing */
    if (b->a == a) {
      b->resumed = 0; mican(b, 0);
      pthread_mutex_lock(b->act); b->a = 0; pthread_mutex_unlock(b->act);
      b->shown = 0; b->vh = 0; b->bare = 1;
    }
    return;
  }
  the = 0;
  ALooper_removeFd(b->main, b->micp[0]); mican(b, 0);
  for (int i = 0; i < NDECK; i++) if (b->decks[i].pid > 0) kill(b->decks[i].pid, 15), waitpid(b->decks[i].pid, 0, 0);
  for (int i = 0; __atomic_load_n(&b->ears, 2) && i < 50; i++) usleep(20000);   /* love gone, its ears hang up */
  b->quit = 1; ALooper_wake(b->looper); pthread_join(b->th, 0);
  for (int i = 0; i < NDECK; i++) {
    deck *d = b->decks + i; char p[640];
    for (int j = 0; j < d->nunder; j++) close(d->under[j]);
    if (d->csock >= 0) close(d->csock);
    if (d->lsock >= 0) close(d->lsock), face(b, d, p, sizeof p), unlink(p);
  }
  close(b->hsock); close(b->esock); close(b->dsock); close(b->logfd); close(b->logw);
  unlink(b->horn); unlink(b->ear); unlink(b->droid);
  if (b->fb) munmap(b->fb, b->fbsz);
  if (!__atomic_load_n(&b->ears, 2)) close(b->micp[0]), close(b->micp[1]), munmap(b, sizeof *b);   /* an ear still up keeps b */
}

/* the service's onStartCommand: its notification, or with an action the quit it carries.
   the quit goes through the activity's end when there is one, a screen left up would come back */
static int onstart(void *e, void *self, void *in, int flags, int id) {
  br *b = the;
  void *const *t = *(void *const **) e;
  void *(*find)(void *, char const *) = t[6]; void (*clear)(void *) = t[17];
  int (*push)(void *, int) = t[19]; void *(*pop)(void *, void *) = t[20];
  void *(*newo)(void *, void *, void *, ...) = t[28]; void *(*cls)(void *, void *) = t[31];
  void *(*mid)(void *, void *, char const *, char const *) = t[33]; void *(*callo)(void *, void *, void *, ...) = t[34];
  void (*callv)(void *, void *, void *, ...) = t[61];
  void *(*smid)(void *, void *, char const *, char const *) = t[113]; void *(*cso)(void *, void *, void *, ...) = t[114];
  void *(*str)(void *, char const *) = t[167];
  if (!b || push(e, 32)) return 2;             /* START_NOT_STICKY */
  void *sc = cls(e, self), *ic = find(e, "android/content/Intent");
  void *ni = mid(e, ic, "<init>", "(Landroid/content/Context;Ljava/lang/Class;)V");
  if (in && callo(e, in, mid(e, ic, "getAction", "()Ljava/lang/String;"))) {
    callv(e, self, mid(e, sc, "stopSelf", "()V"));
    if (b->a) { void *ac = b->a->clazz; b->stay = 0; callv(e, ac, mid(e, cls(e, ac), "finishAndRemoveTask", "()V")); }
    else {
      for (int i = 0; i < NDECK; i++) if (b->decks[i].pid > 0) kill(b->decks[i].pid, 15);
      _exit(0);
    }
  } else {
    char const *pis = "(Landroid/content/Context;ILandroid/content/Intent;I)Landroid/app/PendingIntent;";
    char const *nb0 = "android/app/Notification$Builder";
    void *pc = find(e, "android/app/PendingIntent");
    void *open = newo(e, ic, ni, self, find(e, "android/app/NativeActivity"));
    void *po = cso(e, pc, smid(e, pc, "getActivity", pis), self, 0, open, 0x04000000);   /* FLAG_IMMUTABLE */
    void *quit = newo(e, ic, ni, self, sc);
    callo(e, quit, mid(e, ic, "setAction", "(Ljava/lang/String;)Landroid/content/Intent;"), str(e, "quit"));
    void *pq = cso(e, pc, smid(e, pc, "getService", pis), self, 1, quit, 0x04000000);
    void *cc = find(e, "android/app/NotificationChannel");
    void *ch = newo(e, cc, mid(e, cc, "<init>", "(Ljava/lang/String;Ljava/lang/CharSequence;I)V"), str(e, "love"), str(e, b->label), 2);   /* low: no sound */
    void *nm = callo(e, self, mid(e, sc, "getSystemService", "(Ljava/lang/String;)Ljava/lang/Object;"), str(e, "notification"));
    callv(e, nm, mid(e, cls(e, nm), "createNotificationChannel", "(Landroid/app/NotificationChannel;)V"), ch);
    void *nc = find(e, nb0), *nb = newo(e, nc, mid(e, nc, "<init>", "(Landroid/content/Context;Ljava/lang/String;)V"), self, str(e, "love"));
    callo(e, nb, mid(e, nc, "setSmallIcon", "(I)Landroid/app/Notification$Builder;"), 0x7f010001);   /* droid.l's ic-fg */
    callo(e, nb, mid(e, nc, "setContentTitle", "(Ljava/lang/CharSequence;)Landroid/app/Notification$Builder;"), str(e, b->label));
    callo(e, nb, mid(e, nc, "setContentIntent", "(Landroid/app/PendingIntent;)Landroid/app/Notification$Builder;"), po);
    callo(e, nb, mid(e, nc, "setOngoing", "(Z)Landroid/app/Notification$Builder;"), 1);
    callo(e, nb, mid(e, nc, "addAction", "(ILjava/lang/CharSequence;Landroid/app/PendingIntent;)Landroid/app/Notification$Builder;"), 0, str(e, "quit"), pq);
    void *n = callo(e, nb, mid(e, nc, "build", "()Landroid/app/Notification;"));
    callv(e, self, mid(e, sc, "startForeground", "(ILandroid/app/Notification;)V"), 1, n);
  }
  clear(e); pop(e, 0);
  return 2;
}

/* the service started, onStartCommand laid first; a class not to be had leaves the app without it */
static void service(br *b, ANativeActivity *a) {
  struct { char const *name, *sig; void *fn; } m = {"onStartCommand", "(Landroid/content/Intent;II)I", (void *) onstart};
  void *e = a->env; void *const *t = *(void *const **) e;
  void (*clear)(void *) = t[17]; int (*push)(void *, int) = t[19]; void *(*pop)(void *, void *) = t[20];
  void *(*find)(void *, char const *) = t[6]; void *(*newo)(void *, void *, void *, ...) = t[28];
  void *(*cls)(void *, void *) = t[31]; void *(*mid)(void *, void *, char const *, char const *) = t[33];
  void *(*callo)(void *, void *, void *, ...) = t[34]; void *(*str)(void *, char const *) = t[167];
  int (*reg)(void *, void *, void const *, int) = t[215];
  if (push(e, 16)) { clear(e); b->stay = 0; return; }
  void *ac = a->clazz, *ld = callo(e, ac, mid(e, cls(e, ac), "getClassLoader", "()Ljava/lang/ClassLoader;"));
  void *c = callo(e, ld, mid(e, cls(e, ld), "loadClass", "(Ljava/lang/String;)Ljava/lang/Class;"), str(e, "pics.salt.love.Service"));
  if (c && !thrown(e) && !reg(e, c, &m, 1)) {
    void *ic = find(e, "android/content/Intent");
    void *i = newo(e, ic, mid(e, ic, "<init>", "(Landroid/content/Context;Ljava/lang/Class;)V"), ac, c);
    callo(e, ac, mid(e, cls(e, ac), "startForegroundService", "(Landroid/content/Intent;)Landroid/content/ComponentName;"), i);
  }
  if (thrown(e)) LOG("no service"), b->stay = 0;
  clear(e); pop(e, 0);
  if (!b->stay) the = 0;
}

static void hook(ANativeActivity *a, br *b) {
  a->instance = b;
  a->callbacks->onNativeWindowCreated = created; a->callbacks->onNativeWindowResized = created; a->callbacks->onNativeWindowDestroyed = gone;
  a->callbacks->onInputQueueCreated = qin; a->callbacks->onInputQueueDestroyed = qout;
  a->callbacks->onDestroy = destroy; a->callbacks->onWindowFocusChanged = focus;
  a->callbacks->onStart = start; a->callbacks->onStop = stop;
  a->callbacks->onPause = pause; a->callbacks->onResume = resume;
  immersive(a);
}

void ANativeActivity_onCreate(ANativeActivity *a, void *saved, size_t n) {
  if (the) {
    br *o = the;
    hook(a, o);
    pthread_mutex_lock(o->act); o->a = a; pthread_mutex_unlock(o->act);
    ALooper_wake(o->looper);
    return;
  }
  br *b = mmap(0, sizeof *b, 3, 0x22, -1, 0);
  Dl_info d; dladdr((void *) ANativeActivity_onCreate, &d);
  snprintf(b->dir, sizeof b->dir, "%s", d.dli_fname);
  for (int i = 0; b->dir[i]; i++) if (b->dir[i] == '/') n = (size_t) i;
  b->dir[n] = 0;
  snprintf(b->data, sizeof b->data, "%s", a->internalDataPath);
  snprintf(b->sock, sizeof b->sock, "%s/face", b->data);
  snprintf(b->horn, sizeof b->horn, "%s/horn", b->data);
  snprintf(b->ear, sizeof b->ear, "%s/ear", b->data);
  snprintf(b->droid, sizeof b->droid, "%s/droid", b->data);
  snprintf(b->gpu, sizeof b->gpu, "%s/gpu", b->data);
  b->a = a; b->vm = a->vm; b->d = b->decks;
  for (int i = 0; i < NDECK; i++) b->decks[i].csock = b->decks[i].lsock = -1;
  hook(a, b);
  void *as = AAssetManager_open(a->assetManager, "argv", 3);
  if (as) {
    b->nargv = AAsset_getLength(as);
    if (b->nargv > (long) sizeof b->argv) b->nargv = sizeof b->argv;
    char const *s = AAsset_getBuffer(as);
    for (long i = 0; i < b->nargv; i++) b->argv[i] = s[i];
    AAsset_close(as);
  }
  if ((as = AAssetManager_open(a->assetManager, "stay", 3))) {
    long k = AAsset_getLength(as); char const *s = AAsset_getBuffer(as);
    if (k >= (long) sizeof b->label) k = sizeof b->label - 1;
    for (long i = 0; i < k; i++) b->label[i] = s[i];
    b->stay = 1; the = b;
    AAsset_close(as);
  }
  int lp[2]; pipe2(lp, O_CLOEXEC);             /* every love's stdout and stderr; ours open, so it never ends */
  b->logfd = lp[0]; b->logw = lp[1]; fcntl(lp[0], 4, O_NONBLOCK);   /* F_SETFL: the loop never waits on it */
  struct sockaddr_un hu = {1}; snprintf(hu.path, sizeof hu.path, "%s", b->horn);
  unlink(b->horn);
  b->hsock = socket(1, 1 | O_CLOEXEC, 0);
  bind(b->hsock, &hu, sizeof hu); listen(b->hsock, 2);
  struct sockaddr_un eu = {1}; snprintf(eu.path, sizeof eu.path, "%s", b->ear);
  unlink(b->ear);
  b->esock = socket(1, 1 | O_CLOEXEC, 0);
  bind(b->esock, &eu, sizeof eu); listen(b->esock, 2);
  struct sockaddr_un du = {1}; snprintf(du.path, sizeof du.path, "%s", b->droid);
  unlink(b->droid);
  b->dsock = socket(1, 1 | O_CLOEXEC, 0);
  bind(b->dsock, &du, sizeof du); listen(b->dsock, 4);
  struct sockaddr_un gu = {1}; snprintf(gu.path, sizeof gu.path, "%s", b->gpu);
  unlink(b->gpu);
  b->gsock = socket(1, 1 | O_CLOEXEC, 0);
  bind(b->gsock, &gu, sizeof gu); listen(b->gsock, 2);
  pipe2(b->micp, O_CLOEXEC | O_NONBLOCK);
  b->main = ALooper_forThread(); ALooper_addFd(b->main, b->micp[0], -2, 1, (void *) micpoke, b);   /* POLL_CALLBACK */
  b->mic = !perms(a, 2);
  perms(a, 0);
  if (b->stay) service(b, a);
  lay(b); deckup(b, b->d);
  pthread_create(&b->th, 0, loop, b);
}

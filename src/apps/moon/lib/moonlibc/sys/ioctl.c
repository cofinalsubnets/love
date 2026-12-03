#include "../impl.h"

int ioctl(int fd, unsigned long req, ...) {
  va_list ap; va_start(ap, req);
  long arg = va_arg(ap, long);
  va_end(ap);
  if (__love_osv >= 2) {
    /* the BSDs encode requests otherwise: those whose payload agrees translate, the
     * rest refuse rather than fire a foreign encoding */
    unsigned long fq;
    switch (req) {
      case 21523: fq = 0x40087468UL; break;   /* TIOCGWINSZ: struct winsize agrees */
      case 21524: fq = 0x80087467UL; break;   /* TIOCSWINSZ */
      case 21518: fq = 0x20007461UL; break;   /* TIOCSCTTY: void */
      case 21519: fq = 0x40047477UL; break;   /* TIOCGPGRP: int */
      case 21520: fq = 0x80047476UL; break;   /* TIOCSPGRP: int */
      case 21531: fq = 0x4004667fUL; break;   /* FIONREAD: int */
      case 21525: fq = 0x4004746aUL; break;   /* TIOCMGET: int, the line bits agree */
      case 21528: fq = 0x8004746dUL; break;   /* TIOCMSET */
      /* sound: OSS on freebsd and dragonfly, where _IOR/_IOW swap direction bits; netbsd's audio(4),
       * spelled as linux's _IOC would */
      case 0xc0045002UL: case 0xc0045005UL: case 0xc0045006UL:   /* SNDCTL_DSP_SPEED, SETFMT, CHANNELS */
        fq = __love_osv == 2 || __love_osv == 5 ? req : 0; break;
      case 0x80045017UL: fq = __love_osv == 2 || __love_osv == 5 ? 0x40045017UL : 0; break;   /* SNDCTL_DSP_GETODELAY */
      case 0x40045010UL: fq = __love_osv == 2 || __love_osv == 5 ? 0x80045010UL : 0; break;   /* SNDCTL_DSP_SETTRIGGER */
      case 0x80884115UL: fq = __love_osv == 3 ? 0x40884115UL : 0; break;   /* AUDIO_GETINFO */
      case 0xc0884116UL: fq = __love_osv == 3 ? req : 0; break;            /* AUDIO_SETINFO */
      case 0x80884123UL: fq = __love_osv == 3 ? 0x40884123UL : 0; break;   /* AUDIO_GETBUFINFO */
      default: fq = 0; }
    if (!fq) { errno = ENOSYS; return -1; }
    return (int) er(fb3(NR_fb_ioctl, fd, (long) fq, arg)); }
  return (int) er(sc3(NR_ioctl, fd, (long) req, arg)); }

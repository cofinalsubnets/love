#pragma once
#ifdef __ILP32__
typedef long long time_t;
#else
typedef long time_t;
#endif
typedef long clock_t;
#define CLOCKS_PER_SEC 1000000
#if defined(__ILP32__) && __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
/* the kernel's 16-byte time64 record, tv_nsec its low half: the pad unnamed, as an initializer skips it */
struct timespec { time_t tv_sec; int : 32; long tv_nsec; };
#elif defined(__ILP32__)  /* the kernel's 16-byte time64 record */
struct timespec { time_t tv_sec; long tv_nsec; long __pad; };
#else
struct timespec { long tv_sec; long tv_nsec; };
#endif
/* glibc's layout, gnu's tm_gmtoff and tm_zone included */
struct tm { int tm_sec; int tm_min; int tm_hour; int tm_mday; int tm_mon;
            int tm_year; int tm_wday; int tm_yday; int tm_isdst;
            long tm_gmtoff; char const* tm_zone; };
/* no timezone database: the zone is always utc and tzset a no-op */
void tzset(void);
extern char *tzname[2];
extern long timezone;
extern int daylight;
struct tm * localtime(time_t const*), * gmtime(time_t const*),
          * localtime_r(time_t const*, struct tm*), * gmtime_r(time_t const*, struct tm*);
time_t     mktime(struct tm*);
char *      ctime(time_t const*), *      ctime_r(time_t const*, char*),
     *      asctime(struct tm const*), *      asctime_r(struct tm const*, char*);
double     difftime(time_t, time_t);
unsigned long strftime(char*, unsigned long, char const*, struct tm const*);
#define CLOCK_REALTIME  0
#define CLOCK_MONOTONIC 1
int clock_gettime(int, struct timespec*), nanosleep(struct timespec const*, struct timespec*),
    clock_nanosleep(int, int, struct timespec const*, struct timespec*);
#define TIMER_ABSTIME 1
#define TIME_UTC 1
int timespec_get(struct timespec*, int);
time_t time(time_t*);
clock_t clock(void);

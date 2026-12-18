/* 453-file.c's header: __FILE__ names this file while it is read, and #line renames it */
#define FILE_AT_USE __FILE__
static const char *hfile(void) { return __FILE__; }
static const char *hbase(void) { return __BASE_FILE__; }
#line 30 "453-renamed.h"
static const char *hren(void) { return __FILE__; }
static int hline(void) { return __LINE__; }

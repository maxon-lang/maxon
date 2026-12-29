/* What the members call of C's library, declared here so that they are built without its headers, which would send
 * a name to the very function that is being supplied. Every one is in glibc 2.31 and in musl 1.2.5. */

#ifndef MAXON_LIBC_H
#define MAXON_LIBC_H

#include <stdarg.h>
#include <stddef.h>

#include "supplied.h"

typedef size_t size;
typedef __WCHAR_TYPE__ wide;
typedef __WINT_TYPE__ wide_or_end;
typedef unsigned int socket_length;

typedef struct stream stream;
typedef struct shift_state shift_state;
typedef struct poll_entry poll_entry;
typedef struct time_span time_span;
typedef struct signal_set signal_set;
typedef struct socket_address socket_address;
typedef struct locale_object *locale;

#define END_OF_FILE (-1)
#define EINVAL 22
#define ERANGE 34

extern stream *stdin;

extern int *__errno_location(void);
extern void *malloc(size bytes);
extern void free(void *block);

extern void *memcpy(void *to, const void *from, size count);
extern void *memmove(void *to, const void *from, size count);
extern void *mempcpy(void *to, const void *from, size count);
extern void *memset(void *to, int byte, size count);
extern void explicit_bzero(void *to, size count);

extern size strlen(const char *text);
extern size strnlen(const char *text, size most);
extern char *strcpy(char *to, const char *from);
extern char *stpcpy(char *to, const char *from);
extern char *strcat(char *to, const char *from);
extern char *strncpy(char *to, const char *from, size count);
extern char *stpncpy(char *to, const char *from, size count);
extern char *strncat(char *to, const char *from, size count);

extern wide *wmemcpy(wide *to, const wide *from, size count);
extern wide *wmemmove(wide *to, const wide *from, size count);
extern wide *wmemset(wide *to, wide character, size count);
extern size wcslen(const wide *text);
extern size wcsnlen(const wide *text, size most);
extern wide *wcscpy(wide *to, const wide *from);
extern wide *wcpcpy(wide *to, const wide *from);
extern wide *wcscat(wide *to, const wide *from);
extern wide *wcsncpy(wide *to, const wide *from, size count);
extern wide *wcpncpy(wide *to, const wide *from, size count);
extern wide *wcsncat(wide *to, const wide *from, size count);

/* Not C's in glibc 2.31: lengths.c supplies them. */
extern size strlcpy(char *to, const char *from, size room);
extern size strlcat(char *to, const char *from, size room);
extern size wcslcpy(wide *to, const wide *from, size room);
extern size wcslcat(wide *to, const wide *from, size room);
extern wide *wmempcpy(wide *to, const wide *from, size count);

extern size mbstowcs(wide *to, const char *from, size count);
extern size wcstombs(char *to, const wide *from, size count);
extern size mbsrtowcs(wide *to, const char **from, size count, shift_state *state);
extern size wcsrtombs(char *to, const wide **from, size count, shift_state *state);
extern size mbsnrtowcs(wide *to, const char **from, size bytes, size count, shift_state *state);
extern size wcsnrtombs(char *to, const wide **from, size characters, size count, shift_state *state);
extern size wcrtomb(char *to, wide character, shift_state *state);
extern int wctomb(char *to, wide character);

extern long read(int file, void *to, size count);
extern long pread(int file, void *to, size count, long offset);
extern long readlink(const char *path, char *to, size count);
extern long readlinkat(int directory, const char *path, char *to, size count);
extern long recv(int socket, void *to, size count, int flags);
extern long recvfrom(int socket, void *to, size count, int flags, socket_address *address, socket_length *length);
extern int poll(poll_entry *entries, size count, int timeout);
extern int ppoll(poll_entry *entries, size count, const time_span *timeout, const signal_set *mask);
extern int open(const char *path, int flags, ...);
extern int openat(int directory, const char *path, int flags, ...);
extern int mq_open(const char *name, int flags, ...);

extern char *getcwd(char *to, size count);
extern size confstr(int name, char *to, size count);
extern int getgroups(int count, unsigned *groups);
extern int gethostname(char *to, size count);
extern int getdomainname(char *to, size count);
extern int getlogin_r(char *to, size count);
extern int ttyname_r(int file, char *to, size count);
extern int ptsname_r(int file, char *to, size count);
extern char *realpath(const char *path, char *to);
extern const char *inet_ntop(int family, const void *address, char *to, socket_length count);
extern int inet_pton(int family, const char *text, void *to);

extern size fread(void *to, size each, size count, stream *from);
extern size fread_unlocked(void *to, size each, size count, stream *from);
extern char *fgets(char *to, int count, stream *from);
extern char *fgets_unlocked(char *to, int count, stream *from);
extern wide *fgetws(wide *to, int count, stream *from);
extern wide *fgetws_unlocked(wide *to, int count, stream *from);
extern void flockfile(stream *locked);
extern void funlockfile(stream *locked);
extern int ferror(stream *asked);
extern int getc(stream *from);
extern int ungetc(int byte, stream *to);
extern wide_or_end getwc(stream *from);
extern wide_or_end ungetwc(wide_or_end character, stream *to);

extern int vprintf(const char *format, va_list values);
extern int vfprintf(stream *to, const char *format, va_list values);
extern int vdprintf(int file, const char *format, va_list values);
extern int vasprintf(char **to, const char *format, va_list values);
extern int vsprintf(char *to, const char *format, va_list values);
extern int vsnprintf(char *to, size count, const char *format, va_list values);
extern void vsyslog(int priority, const char *format, va_list values);
extern int vwprintf(const wide *format, va_list values);
extern int vfwprintf(stream *to, const wide *format, va_list values);
extern int vswprintf(wide *to, size count, const wide *format, va_list values);

extern int isspace(int character);
extern int iswspace(wide_or_end character);
extern locale uselocale(locale used);
extern long strtol(const char *text, char **end, int base);
extern unsigned long strtoul(const char *text, char **end, int base);
extern long wcstol(const wide *text, wide **end, int base);
extern unsigned long wcstoul(const wide *text, wide **end, int base);

/* The parsers of C99: glibc's plain names read %a as an extension of its own. */
extern int __isoc99_sscanf(const char *text, const char *format, ...);
extern int __isoc99_fscanf(stream *from, const char *format, ...);
extern int __isoc99_vsscanf(const char *text, const char *format, va_list places);
extern int __isoc99_vfscanf(stream *from, const char *format, va_list places);
extern int __isoc99_swscanf(const wide *text, const wide *format, ...);
extern int __isoc99_fwscanf(stream *from, const wide *format, ...);
extern int __isoc99_vswscanf(const wide *text, const wide *format, va_list places);
extern int __isoc99_vfwscanf(stream *from, const wide *format, va_list places);

#endif

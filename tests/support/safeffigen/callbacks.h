#include <stdarg.h>
#include <stddef.h>

typedef struct db db;
typedef struct point { int x; int y; } point;
typedef int (*visit)(void *user, int count, const char *name, db *d);
typedef void (*printer)(const char *format, ...);
typedef void done(void);

void walk(db *d, visit each, void *user);
void again(db *d, visit each);
void sort(int *base, int (*compare)(const int *a, const int *b));
void moved(void (*)(point *at, char *text, unsigned char *raw), done finish);
void hooked(db *(*make)(void), point (*where)(void), char *(*label)(void), void *(*memory)(int size));
void printing(printer p);
void valued(void (*take)(point p));
visit previous(void);
typedef void (*chars)(void *user, const char *s, int len);
typedef void (*wides)(const wchar_t *w);
void stream(chars each, wides names);

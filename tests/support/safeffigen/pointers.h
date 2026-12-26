#include <stddef.h>

typedef struct db db;
typedef struct point { int x; int y; } point;

void text_in(const char *name, const wchar_t *wide);
void text_out(char *buffer, wchar_t *wide);
void bytes(const unsigned char *in, unsigned char *out);
void numbers(int *one, const double *many);
void flags(_Bool *set);
void points(point *p, const point *q);
void by_value(point p);
void array_exact(int a[4], const int b[2][3]);
void array_points(point p[4], void *all[2]);
void array_open(int a[], char *argv[]);
void untyped(void *data, const void *bytes);
void handle(db *d);
void handles(db **out, void **data, point **list);
void texts(char **out, const char *const *list);
const char *name_of(db *d);
char *copy_of(db *d);
wchar_t *wide_of(db *d);
db *open_db(void);
point *first(db *d);
void *user(db *d);
const unsigned char *column_text(db *d);
signed char *signed_text(db *d);
point origin(void);

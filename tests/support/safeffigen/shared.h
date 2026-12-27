/* A library that several targets share one file of declarations for: what differs between them is its name, C's `long` in a
   typedef of its own, and the functions that each target's `only:` asks for. */

typedef unsigned long row_id;
typedef long span_t;
typedef unsigned int flags_t;
typedef struct shared_handle *shared_handle;
typedef struct shared_point { long x; int y; } shared_point;

#define SHARED_LIMIT 16
#define SHARED_SPAN 100L
#define SHARED_FIRST ((row_id)1)
enum shared_colour { SHARED_NONE = -1, SHARED_RED };

int lib_close(shared_handle handle);
row_id lib_last_row(shared_handle handle);
span_t lib_measure(span_t from, long to, unsigned long size);
int win_set_directory(int kind);
int win_flush(row_id row);
int lib_paint(enum shared_colour colour, flags_t flags);
int posix_lock(int fd);
int x64_count(int a);
int lib_place(shared_point point);

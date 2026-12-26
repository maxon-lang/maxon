typedef struct db db;
typedef db *handle;
typedef db *other_handle;
typedef unsigned long count;
enum color { RED, BLUE };
struct view { const char *title; void (*changed)(int); };

db *open_db(const char *path, enum color c, count n);
void show(const struct view *v, int size[2]);
void each(db *d, void (*call)(db *d, const char *name));

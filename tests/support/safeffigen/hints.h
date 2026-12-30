typedef struct db db;
int count_of(const char *name, int *count);
int open_db(const char *name, db **out);
int close_db(db *d);
void lowest(db *d, int *low);
int size_of(db *d, int *rows, int *columns);

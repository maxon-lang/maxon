// The legacy library that prices_all.c calls.
typedef struct legacy_list legacy_list;
legacy_list *legacy_open(const char *path);
int legacy_count(const legacy_list *list);
int legacy_price(const legacy_list *list, int i);
void legacy_close(legacy_list *list);

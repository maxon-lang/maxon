// The member of legacy_prices.lib. MSVC 19.52.37032, tools 14.52.37025, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS /Brepro /experimental:deterministic /pathmap:<folder>=. legacy_prices.c
//   lib /Brepro /OUT:legacy_prices.lib legacy_prices.obj

#include <stdlib.h>
#include <string.h>
#include "legacy_prices.h"

struct legacy_list { int count; int first; };

legacy_list *legacy_open(const char *path) {
    legacy_list *list = (legacy_list *)malloc(sizeof *list);
    list->count = 1000;
    list->first = (int)strlen(path);
    return list;
}

int legacy_count(const legacy_list *list) { return list->count; }
int legacy_price(const legacy_list *list, int i) { return list->first + i; }
void legacy_close(legacy_list *list) { free(list); }

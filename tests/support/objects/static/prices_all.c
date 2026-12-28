// The member of prices_all.lib: the user's own glue, which makes a thousand small calls one. It calls legacy_prices.lib and
// total of total.dll. MSVC 19.52.37032, tools 14.52.37025, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS /Brepro /experimental:deterministic /pathmap:<folder>=. prices_all.c
//   lib /Brepro /OUT:prices_all.lib prices_all.obj

#include "legacy_prices.h"

__declspec(dllimport) int total(int a, int b);

double total_of_file(const char *path) {
    int sum = 0;
    legacy_list *list = legacy_open(path);
    for (int i = 0; i < legacy_count(list); i++) sum = total(sum, legacy_price(list, i));
    legacy_close(list);
    return sum;
}

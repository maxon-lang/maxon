#define _In_
#define _In_opt_
#define _In_reads_opt_(n)
#define _Out_
#define _Out_opt_
#define _Out_writes_(n)
#define _Out_writes_opt_(n)
#define _Inout_opt_

struct point { int x; int y; };
typedef int pair_t[2];

void looks(_In_opt_ const int first[2], _In_opt_ const pair_t second, _In_reads_opt_(2) const int third[2], _In_opt_ const struct point corners[4], _In_opt_ const int grid[2][3]);
void fills(_Out_opt_ int out[2], _Inout_opt_ int both[2], _Out_writes_opt_(2) int filled[2], _In_opt_ int open[2], _Out_opt_ int rows[2][3], _Out_opt_ struct point ends[2]);
void points(_In_opt_ const struct point *one, _Out_opt_ struct point *two, _Inout_opt_ struct point *three);
void required(const int need[2], _In_ const int told[2], _Out_writes_(2) int room[2]);

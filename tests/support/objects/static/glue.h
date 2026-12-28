// An inline function that both members of glue_md.lib and glue_mt.lib hold, each in a section of its own with the selection
// any, and what one member calls of the other.
__declspec(noinline) __inline int glue_mix(int x) { return x * 31 + 7; }

int glue_other(int x);
void glue_use(char *text);

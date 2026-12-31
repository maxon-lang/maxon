// Functions whose names in the debug information of a Mach-O object are not the names that C asks for them by: assembler
// labels, one of them no name of C, and a name of C++. build.sh records every command.

extern "C" int plain_name(void) { return 1; }

extern "C" int labelled(void) __asm__("_renamed");
extern "C" int labelled(void) { return 2; }

extern "C" int bare(void) __asm__("no_underscore");
extern "C" int bare(void) { return 3; }

int mangled(int x) { return x; }

// A function of nothing with a prototype and one without, each alone in its unit with no type in it. build.sh records the
// commands.

#ifdef KNR
void NAME() {}
#elif defined(__cplusplus)
extern "C" void NAME() {}
#else
void NAME(void) {}
#endif

// Constant strings of CoreFoundation and of 16-bit characters, in blocks.a, which only a program that names the framework can
// take.
#include <CoreFoundation/CoreFoundation.h>

long strings_length(void) { return CFStringGetLength(CFSTR("static")) + CFStringGetLength(CFSTR("caf\u00e9")); }

const unsigned short *strings_wide(void) { return u"wide\u00e9"; }

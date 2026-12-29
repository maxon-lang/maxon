/* __isPlatformVersionAtLeast and __isOSVersionAtLeast, which clang calls for @available and __builtin_available: whether
 * the system that runs is of at least a version, the first of a named platform. compiler-rt's libclang_rt.osx.a has them
 * too; its path holds the compiler's version, so no program is to name it for these.
 *
 * dyld answers where the system has _availability_version_check, which is looked for by name so that a system without it
 * still opens the program. Elsewhere the product's version is read from the kernel, and, as in compiler-rt, what is asked
 * of another platform than macOS is answered with yes, as dyld answers it. */

#include "supplied.h"

typedef struct {
    unsigned int platform;
    unsigned int version;
} build_version;

typedef _Bool (*version_check)(unsigned int count, build_version versions[]);

typedef long dispatch_once_t;

extern void dispatch_once_f(dispatch_once_t *once, void *context, void (*function)(void *));
extern void *dlsym(void *handle, const char *name);
extern int sysctlbyname(const char *name, void *old, unsigned long *old_length, void *replaced, unsigned long length);

#define EVERY_IMAGE ((void *)-2)

#define PLATFORM_MACOS 1u

/* dyld takes a version as one word: the major part in 16 bits, the others in 8. */
enum { MAJOR_BITS = 0xffff, PART_BITS = 0xff, MAJOR_SHIFT = 16, MINOR_SHIFT = 8 };

enum { VERSION_PARTS = 3, VERSION_TEXT_BYTES = 32, DECIMAL = 10 };

static dispatch_once_t found_once;
static version_check check;

/* The version that runs, read where dyld does not answer: 0.0.0 where it cannot be read, so that nothing newer is taken
 * to be there. */
static int running[VERSION_PARTS];

static void read_running(void)
{
    char text[VERSION_TEXT_BYTES];
    unsigned long length = sizeof text - 1;

    if (sysctlbyname("kern.osproductversion", text, &length, 0, 0) != 0) return;
    text[length] = 0;

    int part = 0;
    for (const char *at = text; part < VERSION_PARTS; at++) {
        if (*at == '.') part++;
        else if (*at >= '0' && *at <= '9') running[part] = running[part] * DECIMAL + (*at - '0');
        else break;
    }
}

static void find_answer(void *unused)
{
    (void)unused;
    check = (version_check)dlsym(EVERY_IMAGE, "_availability_version_check");
    if (check == 0) read_running();
}

static int running_is_at_least(int major, int minor, int subminor)
{
    int asked[VERSION_PARTS] = {major, minor, subminor};

    for (int part = 0; part < VERSION_PARTS; part++) {
        if (asked[part] != running[part]) return asked[part] < running[part];
    }
    return 1;
}

static int dyld_says(unsigned int platform, unsigned int major, unsigned int minor, unsigned int subminor)
{
    build_version asked = {platform,
                           (major & MAJOR_BITS) << MAJOR_SHIFT | (minor & PART_BITS) << MINOR_SHIFT | (subminor & PART_BITS)};
    return check(1, &asked);
}

/* A part that its bits cannot hold is asked as the largest or the smallest that they can, not as what is left of it. */
static unsigned int held(int part, int most)
{
    if (part < 0) return 0;
    return (unsigned int)(part > most ? most : part);
}

SUPPLIED int __isOSVersionAtLeast(int major, int minor, int subminor)
{
    dispatch_once_f(&found_once, 0, find_answer);
    if (check == 0) return running_is_at_least(major, minor, subminor);
    return dyld_says(PLATFORM_MACOS, held(major, MAJOR_BITS), held(minor, PART_BITS), held(subminor, PART_BITS));
}

SUPPLIED int __isPlatformVersionAtLeast(unsigned int platform, unsigned int major, unsigned int minor,
                                        unsigned int subminor)
{
    dispatch_once_f(&found_once, 0, find_answer);
    if (check != 0) return dyld_says(platform, major, minor, subminor);
    if (platform != PLATFORM_MACOS) return 1;
    return running_is_at_least((int)major, (int)minor, (int)subminor);
}

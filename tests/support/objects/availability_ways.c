/* The two ways in which runtime/foreign/macos-support/availability.c answers, in one library that a test opens. The
 * functions named `dyld_` call the object that the support archive holds. Those named `kernel_` call a second compilation
 * of the same source, whose look-up of dyld's function finds nothing and whose reading of the kernel's version gives
 * KERNEL_VERSION. runtime/foreign/macos-support/command.txt makes the library. */

#define KERNEL_VERSION "12.6.1"

extern int __isOSVersionAtLeast(int major, int minor, int subminor);
extern int __isPlatformVersionAtLeast(unsigned int platform, unsigned int major, unsigned int minor,
                                      unsigned int subminor);
extern int kernel_is_os_version_at_least(int major, int minor, int subminor);
extern int kernel_is_platform_version_at_least(unsigned int platform, unsigned int major, unsigned int minor,
                                               unsigned int subminor);

__attribute__((visibility("hidden"))) void *no_dlsym(void *handle, const char *name)
{
    (void)handle;
    (void)name;
    return 0;
}

__attribute__((visibility("hidden"))) int told_sysctlbyname(const char *name, void *old, unsigned long *old_length,
                                                            void *replaced, unsigned long length)
{
    (void)name;
    (void)replaced;
    (void)length;
    if (*old_length < sizeof KERNEL_VERSION) return -1;
    __builtin_memcpy(old, KERNEL_VERSION, sizeof KERNEL_VERSION);
    *old_length = sizeof KERNEL_VERSION;
    return 0;
}

int dyld_os(int major, int minor, int subminor)
{
    return __isOSVersionAtLeast(major, minor, subminor);
}

int dyld_platform(int platform, int major, int minor, int subminor)
{
    return __isPlatformVersionAtLeast((unsigned int)platform, (unsigned int)major, (unsigned int)minor,
                                      (unsigned int)subminor);
}

int kernel_os(int major, int minor, int subminor)
{
    return kernel_is_os_version_at_least(major, minor, subminor);
}

int kernel_platform(int platform, int major, int minor, int subminor)
{
    return kernel_is_platform_version_at_least((unsigned int)platform, (unsigned int)major, (unsigned int)minor,
                                               (unsigned int)subminor);
}

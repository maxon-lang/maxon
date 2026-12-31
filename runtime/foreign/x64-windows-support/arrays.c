/* The functions by which C++ constructs and destroys an array of objects one element after another, which cl calls
 * where an array's class has a destructor. Where a constructor throws, the elements before it are destroyed, last first,
 * as C++ asks, and where a destructor throws, those before it are destroyed too. A destructor that throws while an
 * exception already destroys the array ends the process by terminate. cxxnames.txt gives each function the names by which
 * C++ asks for it: each has a form whose count is a size_t and one whose count is an int. */

#define CPP_EXCEPTION 0xE06D7363UL

/* The code of the exception that a filter of __except is asked about, and whether a __finally block runs for an
 * exception. */
unsigned long __cdecl _exception_code(void);
int __cdecl _abnormal_termination(void);

__declspec(dllimport) __declspec(noreturn) void __cdecl terminate(void);

typedef unsigned long long u64;

/* A member function takes its object first. A constructor of a class with virtual base classes takes also whether it is
 * to construct them, which one of any other class does not read. */
typedef void(__cdecl *constructor)(void *element, int with_virtual_bases);
typedef void(__cdecl *copier)(void *element, const void *from, int with_virtual_bases);
typedef void(__cdecl *destroyer)(void *element);

static int ends_on_cpp(unsigned long code)
{
    if (code == CPP_EXCEPTION) terminate();
    return 0;
}

/* Destroys the elements of an array that is being unwound, last first. */
static void unwind_elements(char *array, u64 size, u64 count, destroyer destroy)
{
    __try {
        while (count > 0) destroy(array + --count * size);
    } __except (ends_on_cpp(_exception_code())) {
    }
}

static void construct(char *array, u64 size, u64 count, constructor build, destroyer destroy)
{
    u64 built = 0;
    __try {
        while (built < count) {
            build(array + built * size, 1);
            built++;
        }
    } __finally {
        if (_abnormal_termination()) unwind_elements(array, size, built, destroy);
    }
}

static void copy(char *array, const char *from, u64 size, u64 count, copier build, destroyer destroy)
{
    u64 built = 0;
    __try {
        while (built < count) {
            build(array + built * size, from + built * size, 1);
            built++;
        }
    } __finally {
        if (_abnormal_termination()) unwind_elements(array, size, built, destroy);
    }
}

static void destruct(char *array, u64 size, u64 count, destroyer destroy)
{
    u64 left = count;
    __try {
        while (left > 0) {
            left--;
            destroy(array + left * size);
        }
    } __finally {
        if (_abnormal_termination()) unwind_elements(array, size, left, destroy);
    }
}

void __cdecl __maxon_construct_array(void *array, u64 size, u64 count, constructor build, destroyer destroy)
{
    construct(array, size, count, build, destroy);
}

void __cdecl __maxon_construct_array_int(void *array, u64 size, int count, constructor build, destroyer destroy)
{
    construct(array, size, count < 0 ? 0 : (u64)count, build, destroy);
}

void __cdecl __maxon_copy_array(void *array, const void *from, u64 size, u64 count, copier build, destroyer destroy)
{
    copy(array, from, size, count, build, destroy);
}

void __cdecl __maxon_copy_array_int(void *array, const void *from, u64 size, int count, copier build, destroyer destroy)
{
    copy(array, from, size, count < 0 ? 0 : (u64)count, build, destroy);
}

void __cdecl __maxon_destroy_array(void *array, u64 size, u64 count, destroyer destroy)
{
    destruct(array, size, count, destroy);
}

void __cdecl __maxon_destroy_array_int(void *array, u64 size, int count, destroyer destroy)
{
    destruct(array, size, count < 0 ? 0 : (u64)count, destroy);
}

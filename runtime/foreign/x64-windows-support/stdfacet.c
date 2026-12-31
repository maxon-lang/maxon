/* std::_Facet_Register, which the static part of Visual C++'s standard library has: it keeps each facet of a locale
 * that was made when it was first asked for, and releases them at the end. The initializer stands in .CRT$XCL, so that it
 * registers the release before the library's static objects are constructed and the release runs after their
 * destructors, which may still write through a stream. */

typedef unsigned long long u64;

__declspec(dllimport) void *__cdecl malloc(u64 bytes);
__declspec(dllimport) void __cdecl free(void *block);

int __cdecl atexit(void(__cdecl *function)(void));
__declspec(noreturn) void __cdecl __maxon_throw_bad_alloc(void);

/* std::_Xbad_alloc of msvcp140.dll, whose facets these are. */
#pragma comment(linker, "/alternatename:__maxon_throw_bad_alloc=?_Xbad_alloc@std@@YAXXZ")

/* The first words of a facet's virtual table: its destructor, which frees it where the flags say so, and the counting of
 * its users, of which the release gives the facet where it was the last. */
typedef struct facet facet;
typedef struct {
    void *(__cdecl *destroy)(facet *self, unsigned int flags);
    void(__cdecl *use)(facet *self);
    facet *(__cdecl *release)(facet *self);
} facet_functions;
struct facet {
    const facet_functions *functions;
};

#define AND_FREES_IT 1

typedef struct registered {
    struct registered *next;
    facet *kept;
} registered;

static registered *facets;

/* The library that registers a facet holds the lock of its locales. */
void __cdecl __maxon_facet_register(facet *added)
{
    registered *entry = malloc(sizeof *entry);
    if (entry == 0) __maxon_throw_bad_alloc();

    entry->kept = added;
    entry->next = facets;
    facets = entry;
}

static void __cdecl release_facets(void)
{
    while (facets != 0) {
        registered *last = facets;
        facet *unused = last->kept->functions->release(last->kept);
        facets = last->next;
        if (unused != 0) unused->functions->destroy(unused, AND_FREES_IT);
        free(last);
    }
}

static void __cdecl release_at_exit(void)
{
    atexit(release_facets);
}

typedef void(__cdecl *initializer)(void);

#pragma section(".CRT$XCL", long, read)

/* Not static, or the compiler drops a pointer that nothing names. */
__declspec(allocate(".CRT$XCL")) const initializer __maxon_facet_release_initializer = release_at_exit;

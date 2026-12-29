// A constructor that counts the pages of the program's static libraries that its process can read, those of other types among them.
#include <errno.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <string.h>
#include <unistd.h>

enum { PAGE_BYTES = 16384 };

static int pages, open_at_start;

// access reads the path that it is given, and says by EFAULT that it cannot.
static int is_open(const char *page) { return access(page, F_OK) == 0 || errno != EFAULT; }

static int open_pages(void) {
    const struct mach_header_64 *image = (const void *)_dyld_get_image_header(0);
    const char *command = (const char *)(image + 1);
    uint64_t linked_at = 0;
    int found = 0;
    pages = 0;
    for (uint32_t i = 0; i < image->ncmds; i++) {
        const struct segment_command_64 *segment = (const void *)command;
        command += segment->cmdsize;
        if (segment->cmd != LC_SEGMENT_64) continue;
        if (strcmp(segment->segname, SEG_TEXT) == 0) linked_at = segment->vmaddr;
        if (strncmp(segment->segname, "__FOREIGN_", 10) != 0) continue;
        for (uint64_t at = 0; at < segment->vmsize; at += PAGE_BYTES, pages++)
            found += is_open((const char *)image + (segment->vmaddr - linked_at) + at);
    }
    return found;
}

__attribute__((constructor)) static void look(void) { open_at_start = open_pages(); }

int early_open_at_start(void) { return open_at_start; }

int early_open_now(void) { return open_pages(); }

int early_pages(void) { return pages; }

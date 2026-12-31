// A constructor that has a process that it forks store to a constant that holds an address, and keeps how that process ended. The address is of a
// dynamic library's function: the worker writes that one alone, and so opens and seals its page, while those of the library itself are in the file.
#include <sys/wait.h>
#include <unistd.h>

typedef pid_t (*identity)(void);

static const identity places[] = {getpid, getppid};

// The compiler does not know where this leads, so it can leave out no store there.
static const identity *volatile constants = places;

static int status = -1;

__attribute__((constructor)) static void store(void) {
    pid_t child = fork();
    if (child == 0) {
        *(identity *)constants = getppid;
        _exit(0);
    }
    if (child > 0) waitpid(child, &status, 0);
}

int early_store_status(void) { return status; }

int early_constants_hold(void) { return constants[0] == getpid && constants[1] == getppid; }

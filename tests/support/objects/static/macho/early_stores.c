// A constructor that has a process that it forks store to a constant that holds an address, and keeps how that process ended.
#include <sys/wait.h>
#include <unistd.h>

static int first, second;
static int *const places[] = {&first, &second};

// The compiler does not know where this leads, so it can leave out no store there.
static int *const *volatile constants = places;

static int status = -1;

__attribute__((constructor)) static void store(void) {
    pid_t child = fork();
    if (child == 0) {
        *(int **)constants = &second;
        _exit(0);
    }
    if (child > 0) waitpid(child, &status, 0);
}

int early_store_status(void) { return status; }

int early_constants_hold(void) { return constants[0] == &first && constants[1] == &second; }

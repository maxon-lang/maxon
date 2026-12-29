// A constructor that forks and returns in both processes, and a function that does so in the place of the routine that starts the library. The first
// process waits for the second to end, so whatever that does comes before the first goes on.
#include <stdio.h>
#include <sys/wait.h>
#include <unistd.h>

static int status = -1;

static pid_t split(void) {
    pid_t child = fork();
    if (child > 0) waitpid(child, &status, 0);
    return child;
}

__attribute__((constructor)) static void begin(void) { split(); }

int early_fork_status(void) { return status; }

// Tells in both processes that the library is not started, and in the first how the second ended.
int early_refuse(void) {
    if (split() != 0) dprintf(STDOUT_FILENO, "a process forked by a start that fails: status %d\n", status);
    return 1;
}

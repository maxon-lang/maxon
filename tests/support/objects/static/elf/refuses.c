// A library that has Linux refuse the process a call from its load on: the one that the variable REFUSES names.
#include <errno.h>
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/syscall.h>

#define LOADED(field) BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, field))
#define ALLOWED BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW)
#define REFUSED BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | EPERM)

static void filter(struct sock_filter *steps, size_t count) {
    struct sock_fprog program = {(unsigned short)count, steps};
    if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) != 0 || prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &program) != 0) abort();
}

__attribute__((constructor)) static void refuse(void) {
    const char *refused = getenv("REFUSES");
    if (refused == NULL) return;
    if (strcmp(refused, "munmap") == 0) {
        struct sock_filter steps[] = {LOADED(nr), BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, SYS_munmap, 0, 1), REFUSED, ALLOWED};
        filter(steps, sizeof steps / sizeof steps[0]);
    } else {
        // Only a mapping over what is there, which the loader makes as well.
        struct sock_filter steps[] = {LOADED(nr), BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, SYS_mmap, 0, 3), LOADED(args[3]),
                                      BPF_JUMP(BPF_JMP | BPF_JSET | BPF_K, MAP_FIXED, 0, 1), REFUSED, ALLOWED};
        filter(steps, sizeof steps / sizeof steps[0]);
    }
}

int refuses_loaded(void) { return 1; }

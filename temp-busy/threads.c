// A program that starts some threads, has them meet, and ends. Its file is then written again (busy3.py).
#define _GNU_SOURCE
#include <pthread.h>
#include <sys/mman.h>
#include <unistd.h>
#include <stdlib.h>

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static int met;

static void *meet(void *unused) {
    for (int i = 0; i < 200; i++) {
        pthread_mutex_lock(&lock);
        met++;
        pthread_mutex_unlock(&lock);
    }
    return unused;
}

int main(int argc, char **argv) {
    int count = argc > 1 ? atoi(argv[1]) : 4;
    pthread_t threads[64];
    for (int i = 0; i < count; i++)
        pthread_create(&threads[i], 0, meet, 0);
    for (int i = 0; i < count; i++)
        pthread_join(threads[i], 0);
    for (int i = 0; argc > 2 && i < atoi(argv[2]); i++) {
        long bytes = 1L << 30;
        int fd = memfd_create("section", MFD_CLOEXEC);
        if (fd < 0 || ftruncate(fd, bytes) != 0) return 1;
        char *at = mmap(0, bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
        if (at == MAP_FAILED) return 1;
        madvise(at, bytes, MADV_DONTDUMP);
        munmap(at, bytes);
        close(fd);
    }
    return 0;
}

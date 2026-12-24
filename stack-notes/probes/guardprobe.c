// Stacks carved from shared mappings: what a guard costs by mprotect and by MADV_GUARD_INSTALL (Linux 6.13).
// guardprobe <count> <strideMiB> <none|mprotect|madvise>
#define _GNU_SOURCE
#include <errno.h>
#include <signal.h>
#include <setjmp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#ifndef MADV_GUARD_INSTALL
#define MADV_GUARD_INSTALL 102
#endif
#define PAGE 4096UL
#define PER_ARENA 1024UL
// Slots start half a leaf table past a 2 MiB boundary, so a stack's top and the next slot's guard share one page table.
#define SHIFT (1UL << 20)
static sigjmp_buf back;
static void fault(int s) { siglongjmp(back, 1); }
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e6 + t.tv_nsec / 1e3; }
static long lines(const char *path) { FILE *f = fopen(path, "r"); long n = 0; int c; while ((c = fgetc(f)) != EOF) n += c == '\n'; fclose(f); return n; }
static void status(void) {
	FILE *f = fopen("/proc/self/status", "r"); char l[256];
	while (fgets(l, sizeof l, f)) if (!strncmp(l, "VmRSS", 5) || !strncmp(l, "VmPTE", 5)) { l[strcspn(l, "\n")] = 0; printf("  %s", l); }
	fclose(f);
}
int main(int argc, char **argv) {
	unsigned long count = strtoul(argv[1], 0, 10), stride = strtoul(argv[2], 0, 10) << 20;
	const char *guard = argv[3];
	char **low = malloc(count * sizeof *low);
	double t = now();
	for (unsigned long i = 0; i < count; i += PER_ARENA) {
		char *raw = mmap(0, stride * (PER_ARENA + 1), PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
		if (raw == MAP_FAILED) { printf("mmap failed at %lu: %s\n", i, strerror(errno)); return 1; }
		char *base = (char *)(((unsigned long)raw + (2UL << 20) - 1) & ~((2UL << 20) - 1)) + SHIFT;
		for (unsigned long k = 0; k < PER_ARENA && i + k < count; k++) {
			char *s = low[i + k] = base + k * stride;
			int r = 0;
			if (!strcmp(guard, "mprotect")) r = mprotect(s, PAGE, PROT_NONE);
			if (!strcmp(guard, "madvise")) r = madvise(s, PAGE, MADV_GUARD_INSTALL);
			if (r) { printf("guard failed at %lu: %s\n", i + k, strerror(errno)); return 1; }
		}
	}
	double carved = now();
	for (unsigned long i = 0; i < count; i++) low[i][stride - 8] = 1;
	double touched = now();
	printf("%s n=%lu stride=%luMiB  carve+guard %.2f us  first touch %.2f us  maps %ld ", guard, count, stride >> 20,
		(carved - t) / count, (touched - carved) / count, lines("/proc/self/maps"));
	status();
	signal(SIGSEGV, fault); signal(SIGBUS, fault);
	int stopped = 0;
	if (!sigsetjmp(back, 1)) low[count / 2][100] = 1; else stopped = 1;
	double r = now();
	for (unsigned long i = 0; i < count; i++) madvise(low[i] + PAGE, stride - PAGE, MADV_DONTNEED);
	double given = now();
	int still = 0;
	if (!sigsetjmp(back, 1)) low[count / 2][100] = 1; else still = 1;
	printf("\n  overflow faults: %s  after giving back: %s  give back %.2f us\n", stopped ? "yes" : "NO", still ? "yes" : "NO", (given - r) / count);
	return 0;
}

// cprobe METHOD BURSTS SECONDS [calls] [noread]
//   METHOD  a     setitimer(ITIMER_PROF) at 100 a second
//           b     a real-time timer thread that pthread_kills SIGPROF at 100 a second
//           none  no profiling
//   BURSTS  short (1 and 4 ms), long (100 and 400 ms), steady (first only: no sleep, no kernel entry)
//   noread  no thread-clock read around the parts (each read is a system call, where ITIMER_PROF
//           signals collect), so no shares by clock either
// cprobe burn SECONDS   a busy loop that ends by itself
#include <dlfcn.h>
#include <mach-o/getsect.h>
#include <mach-o/ldsyms.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <mach/thread_policy.h>
#include <pthread.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <sys/time.h>
#include <sys/ucontext.h>
#include <time.h>
#include <unistd.h>

#define NOINLINE __attribute__((noinline, aligned(64)))
#define RATE 100
#define MAX_SAMPLES (1 << 20)
#define MAX_TICKS (1 << 18)

enum { W_OTHER, W_FIRST, W_SECOND, W_CALLS, W_COUNT };
static const char *where_name[W_COUNT] = {"other", "first", "second", "calls"};

static volatile sig_atomic_t where_now;
static volatile sig_atomic_t asleep;

struct sample {
    uint64_t pc;
    uint8_t where, asleep;
};
static struct sample samples[MAX_SAMPLES];
static atomic_uint nsamples;

static void on_prof(int sig, siginfo_t *info, void *ctx) {
    (void)sig;
    (void)info;
    ucontext_t *uc = ctx;
    unsigned i = atomic_fetch_add_explicit(&nsamples, 1, memory_order_relaxed);
    if (i >= MAX_SAMPLES) return;
    samples[i].pc = arm_thread_state64_get_pc(uc->uc_mcontext->__ss);
    samples[i].where = (uint8_t)where_now;
    samples[i].asleep = (uint8_t)asleep;
}

static uint64_t wall_ns(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW); }
static uint64_t cpu_ns(void) { return clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID); }

static volatile uint64_t sink;

static inline __attribute__((always_inline)) void spin(uint64_t n) {
    uint64_t x = sink;
#pragma clang loop unroll(disable)
    for (uint64_t i = 0; i < n; i++) x = x * 6364136223846793005ULL + 1442695040888963407ULL;
    sink = x;
}

NOINLINE void first(uint64_t n) {
    where_now = W_FIRST;
    spin(n);
    where_now = W_OTHER;
}

NOINLINE void second(uint64_t n) {
    where_now = W_SECOND;
    spin(4 * n);
    where_now = W_OTHER;
}

// getppid() is a real system call on every run: libSystem caches getpid but not this.
NOINLINE void calls(uint64_t n) {
    where_now = W_CALLS;
    uint64_t sum = 0;
    for (uint64_t i = 0; i < n; i++) sum += (uint64_t)getppid();
    sink = sum;
    where_now = W_OTHER;
}

// ---- method b
static mach_timebase_info_data_t tb;
static pthread_t worker;
static atomic_int stop_timer;
static uint64_t ticks_total, ticks_skipped_asleep, ticks_sent, ticks_missed;
static uint64_t late_ns[MAX_TICKS];
static uint64_t nlate;

static uint64_t to_abs(uint64_t ns) { return ns * tb.denom / tb.numer; }
static uint64_t to_ns(uint64_t a) { return a * tb.numer / tb.denom; }

static uint64_t eintr_count;

// One trap with an absolute deadline: nanosleep() with a remainder also asks the clock server by
// Mach message, a second kernel entry for ITIMER_PROF signals to collect on.
static void sleep_ms(int ms) {
    uint64_t deadline = mach_absolute_time() + to_abs((uint64_t)ms * 1000000ULL);
    asleep = 1;
    for (;;) {
        kern_return_t kr = mach_wait_until(deadline);
        if (kr == KERN_SUCCESS) break;
        if (kr != KERN_ABORTED) {
            fprintf(stderr, "mach_wait_until: %d\n", kr);
            exit(2);
        }
        eintr_count++;
    }
    asleep = 0;
}

static void *timer_thread(void *arg) {
    (void)arg;
    sigset_t set;
    sigemptyset(&set);
    sigaddset(&set, SIGPROF);
    pthread_sigmask(SIG_BLOCK, &set, NULL);

    uint64_t period = to_abs(1000000000ULL / RATE);
    thread_time_constraint_policy_data_t p = {
        .period = (uint32_t)period,
        .computation = (uint32_t)to_abs(100000),
        .constraint = (uint32_t)to_abs(500000),
        .preemptible = 1,
    };
    kern_return_t kr = thread_policy_set(pthread_mach_thread_np(pthread_self()), THREAD_TIME_CONSTRAINT_POLICY,
                                         (thread_policy_t)&p, THREAD_TIME_CONSTRAINT_POLICY_COUNT);
    if (kr != KERN_SUCCESS) {
        fprintf(stderr, "thread_policy_set: %d\n", kr);
        exit(2);
    }

    uint64_t next = mach_absolute_time() + period;
    while (!atomic_load(&stop_timer)) {
        mach_wait_until(next);
        uint64_t now = mach_absolute_time();
        if (atomic_load(&stop_timer)) break;
        if (nlate < MAX_TICKS) late_ns[nlate++] = now > next ? to_ns(now - next) : 0;
        ticks_total++;
        if (asleep) {
            ticks_skipped_asleep++;
        } else {
            int err = pthread_kill(worker, SIGPROF);
            if (err) {
                fprintf(stderr, "pthread_kill: %s\n", strerror(err));
                exit(2);
            }
            ticks_sent++;
        }
        next += period;
        // A tick that is a whole period late is dropped, not sent in a burst.
        while (next <= now) {
            next += period;
            ticks_missed++;
        }
    }
    return NULL;
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return x < y ? -1 : x > y;
}

// ---- report
enum { P_FIRST, P_SECOND, P_CALLS, P_GETPPID, P_WAIT, P_READ, P_OTHER, P_COUNT };
static const char *pc_name[P_COUNT] = {"first", "second", "calls", "getppid", "wait", "clockrd", "other"};

#define MAX_OTHER 64
static char other_names[MAX_OTHER][96];
static unsigned other_counts[MAX_OTHER];
static int nother;

static void note_other(const char *name) {
    for (int i = 0; i < nother; i++)
        if (!strcmp(other_names[i], name)) {
            other_counts[i]++;
            return;
        }
    if (nother < MAX_OTHER) {
        snprintf(other_names[nother], sizeof other_names[0], "%s", name);
        other_counts[nother++] = 1;
    }
}

static int classify(uint64_t pc) {
    unsigned long size = 0;
    const uint8_t *text = getsectiondata(&_mh_execute_header, "__TEXT", "__text", &size);
    uint64_t lo = (uint64_t)text, hi = lo + size;
    Dl_info di;
    if (!dladdr((void *)pc, &di) || !di.dli_sname) {
        note_other("?");
        return P_OTHER;
    }
    if (di.dli_fbase == (const void *)&_mh_execute_header) {
        if (pc < lo || pc >= hi) {
            note_other("(stub of this program)");
            return P_OTHER;
        }
        if (!strcmp(di.dli_sname, "first")) return P_FIRST;
        if (!strcmp(di.dli_sname, "second")) return P_SECOND;
        if (!strcmp(di.dli_sname, "calls")) return P_CALLS;
    } else {
        if (strstr(di.dli_sname, "getppid")) return P_GETPPID;
        if (strstr(di.dli_sname, "mach_wait_until")) return P_WAIT;
        if (strstr(di.dli_sname, "thread_selfusage")) return P_READ;
    }
    note_other(di.dli_sname);
    return P_OTHER;
}

static double pct(double a, double b) { return b > 0 ? 100.0 * a / b : 0.0; }
static double tv_s(struct timeval t) { return (double)t.tv_sec + (double)t.tv_usec / 1e6; }

int main(int argc, char **argv) {
    if (argc == 3 && !strcmp(argv[1], "burn")) {
        uint64_t end = wall_ns() + (uint64_t)atoi(argv[2]) * 1000000000ULL;
        while (wall_ns() < end) spin(1000000);
        return 0;
    }
    int with_calls = 0, noread = 0, bad = argc < 4;
    for (int i = 4; i < argc; i++) {
        if (!strcmp(argv[i], "calls"))
            with_calls = 1;
        else if (!strcmp(argv[i], "noread"))
            noread = 1;
        else
            bad = 1;
    }
    if (bad) {
        fprintf(stderr, "usage: cprobe a|b|none short|long|steady SECONDS [calls] [noread]\n");
        return 2;
    }
    const char *method = argv[1], *bursts = argv[2];
    int use_a = !strcmp(method, "a"), use_b = !strcmp(method, "b");
    int steady = !strcmp(bursts, "steady"), is_long = !strcmp(bursts, "long");
    int secs = atoi(argv[3]);
    if ((!use_a && !use_b && strcmp(method, "none")) || (!steady && !is_long && strcmp(bursts, "short")) ||
        secs <= 0 || (steady && with_calls)) {
        fprintf(stderr, "bad arguments\n");
        return 2;
    }
    mach_timebase_info(&tb);

    // n turns of `first` take the burst length: best of five, as the Go program, but timed by the
    // thread's CPU clock, which a busy machine does not stretch.
    double target = is_long ? 100e6 : 1e6;
    uint64_t n = 100000000, best = UINT64_MAX;
    for (int i = 0; i < 5; i++) {
        uint64_t s = cpu_ns();
        first(n);
        uint64_t d = cpu_ns() - s;
        if (d < best) best = d;
    }
    n = (uint64_t)((double)n * target / (double)best);
    uint64_t m = 0;
    if (with_calls) {
        uint64_t m0 = 2000000, mbest = UINT64_MAX;
        for (int i = 0; i < 5; i++) {
            uint64_t s = cpu_ns();
            calls(m0);
            uint64_t d = cpu_ns() - s;
            if (d < mbest) mbest = d;
        }
        m = (uint64_t)((double)m0 * target / (double)mbest);
    }

    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_sigaction = on_prof;
    sa.sa_flags = SA_RESTART | SA_SIGINFO;
    sigemptyset(&sa.sa_mask);
    if (sigaction(SIGPROF, &sa, NULL)) {
        perror("sigaction");
        return 2;
    }

    struct rusage r0, r1;
    getrusage(RUSAGE_SELF, &r0);
    uint64_t wall0 = wall_ns(), cpu0 = cpu_ns();

    pthread_t timer;
    if (use_a) {
        struct itimerval it = {{0, 1000000 / RATE}, {0, 1000000 / RATE}};
        if (setitimer(ITIMER_PROF, &it, NULL)) {
            perror("setitimer");
            return 2;
        }
    }
    if (use_b) {
        worker = pthread_self();
        if (pthread_create(&timer, NULL, timer_thread, NULL)) {
            perror("pthread_create");
            return 2;
        }
    }

    uint64_t part_cpu[W_COUNT] = {0};
    uint64_t end = wall0 + (uint64_t)secs * 1000000000ULL;
    unsigned units = 0;
#define READ_CPU() (noread ? 0 : cpu_ns())
    // wall_ns() is answered from the commpage, so this loop never enters the kernel.
    while (steady && wall_ns() < end) {
        first(n);
        units++;
    }
    for (unsigned k = 0; !steady && wall_ns() < end; k++, units++) {
        uint64_t c0 = READ_CPU();
        first(n);
        uint64_t c1 = READ_CPU();
        part_cpu[W_FIRST] += c1 - c0;
        sleep_ms(2 + k % 2);
        c0 = READ_CPU();
        second(n);
        c1 = READ_CPU();
        part_cpu[W_SECOND] += c1 - c0;
        sleep_ms(2 + (k / 2) % 2);
        if (with_calls) {
            c0 = READ_CPU();
            calls(m);
            c1 = READ_CPU();
            part_cpu[W_CALLS] += c1 - c0;
            sleep_ms(2 + (k / 4) % 2);
        }
    }

    if (use_a) {
        struct itimerval off = {{0, 0}, {0, 0}};
        setitimer(ITIMER_PROF, &off, NULL);
    }
    if (use_b) {
        atomic_store(&stop_timer, 1);
        pthread_join(timer, NULL);
    }
    signal(SIGPROF, SIG_IGN);
    uint64_t cpu1 = cpu_ns(), wall1 = wall_ns();
    getrusage(RUSAGE_SELF, &r1);
    if (steady) part_cpu[W_FIRST] = cpu1 - cpu0;

    unsigned total = atomic_load(&nsamples);
    if (total > MAX_SAMPLES) {
        fprintf(stderr, "sample array full\n");
        return 2;
    }
    unsigned cross[2][W_COUNT][P_COUNT] = {0};
    unsigned by_where[W_COUNT] = {0}, by_pc[P_COUNT] = {0}, in_sleep_mark = 0;
    for (unsigned i = 0; i < total; i++) {
        int p = classify(samples[i].pc);
        cross[samples[i].asleep][samples[i].where][p]++;
        by_pc[p]++;
        if (samples[i].asleep)
            in_sleep_mark++;
        else
            by_where[samples[i].where]++;
    }

    double cpu = (double)(cpu1 - cpu0) / 1e9, wall = (double)(wall1 - wall0) / 1e9;
    double user = tv_s(r1.ru_utime) - tv_s(r0.ru_utime), sys = tv_s(r1.ru_stime) - tv_s(r0.ru_stime);
    double c1f = (double)part_cpu[W_FIRST], c2f = (double)part_cpu[W_SECOND], c3f = (double)part_cpu[W_CALLS];
    double parts = c1f + c2f + c3f;

    printf("method=%s bursts=%s calls=%d noread=%d secs=%d units=%u n=%llu m=%llu\n", method, bursts, with_calls,
           noread, secs, units, (unsigned long long)n, (unsigned long long)m);
    printf("wall %.2f s, thread CPU %.3f s, process user %.3f s, system %.3f s, sleeps interrupted %llu\n", wall, cpu,
           user, sys, (unsigned long long)eintr_count);
    printf("by the thread clock: first %.3f s, second %.3f s, calls %.3f s, rest %.3f s\n", c1f / 1e9, c2f / 1e9,
           c3f / 1e9, cpu - parts / 1e9);
    printf("first/(first+second): clock %.1f%%\n", pct(c1f, c1f + c2f));
    if (!noread && !steady && units)
        printf("mean burst by the thread clock: first %.2f ms, second %.2f ms\n", c1f / 1e6 / units,
               c2f / 1e6 / units);
    if (with_calls) printf("calls/(three parts): clock %.1f%%\n", pct(c3f, parts));

    double fm = 0, fp = 0, km = 0, kp = 0;
    unsigned sleep_pc = by_pc[P_WAIT];
    if (use_a || use_b) {
        unsigned w1 = by_where[W_FIRST], w2 = by_where[W_SECOND], w3 = by_where[W_CALLS];
        fm = pct(w1, w1 + w2);
        fp = pct(by_pc[P_FIRST], by_pc[P_FIRST] + by_pc[P_SECOND]);
        unsigned pc3 = by_pc[P_CALLS] + by_pc[P_GETPPID];
        km = pct(w3, w1 + w2 + w3);
        kp = pct(pc3, by_pc[P_FIRST] + by_pc[P_SECOND] + pc3);
        printf("first/(first+second): samples by mark %.1f%% (%u/%u), by pc %.1f%% (%u/%u)\n", fm, w1, w1 + w2, fp,
               by_pc[P_FIRST], by_pc[P_FIRST] + by_pc[P_SECOND]);
        if (with_calls) printf("calls/(three parts): samples by mark %.1f%%, by pc %.1f%%\n", km, kp);
        printf("samples %u; thread CPU x %d = %.0f (ratio %.3f); process CPU x %d = %.0f\n", total, RATE, cpu * RATE,
               (double)total / (cpu * RATE), RATE, (user + sys) * RATE);
        printf("samples in sleep: by mark %u, by pc %u; in the thread-clock read: %u\n", in_sleep_mark, sleep_pc,
               by_pc[P_READ]);
        printf("mark (rows) by pc (columns):\n%-14s", "");
        for (int p = 0; p < P_COUNT; p++) printf("%9s", pc_name[p]);
        printf("\n");
        for (int s = 0; s < 2; s++)
            for (int w = 0; w < W_COUNT; w++) {
                unsigned any = 0;
                for (int p = 0; p < P_COUNT; p++) any += cross[s][w][p];
                if (!any) continue;
                char label[24];
                snprintf(label, sizeof label, "%s%s", s ? "asleep/" : "", where_name[w]);
                printf("%-14s", label);
                for (int p = 0; p < P_COUNT; p++) printf("%9u", cross[s][w][p]);
                printf("\n");
            }
        for (int i = 0; i < nother; i++) printf("  other pc: %s x%u\n", other_names[i], other_counts[i]);
    }

    double med = 0, p90 = 0;
    if (use_b) {
        qsort(late_ns, nlate, sizeof late_ns[0], cmp_u64);
        if (nlate) {
            med = (double)late_ns[nlate / 2] / 1000.0;
            p90 = (double)late_ns[nlate * 9 / 10] / 1000.0;
        }
        printf("ticks %llu: sent %llu (received %u), skipped asleep %llu, missed (a period late) %llu\n",
               (unsigned long long)ticks_total, (unsigned long long)ticks_sent, total,
               (unsigned long long)ticks_skipped_asleep, (unsigned long long)ticks_missed);
        printf("tick lateness: median %.1f us, 90th percentile %.1f us\n", med, p90);
    }

    printf("RESULT method=%s bursts=%s calls=%d noread=%d clk_first=%.1f mark_first=%.1f pc_first=%.1f clk_calls=%.1f "
           "mark_calls=%.1f pc_calls=%.1f cpu=%.2f samples=%u ratio=%.3f sleep_mark=%u sleep_pc=%u read_pc=%u skipped=%llu "
           "missed=%llu late_med=%.0f late_p90=%.0f\n",
           method, bursts, with_calls, noread, pct(c1f, c1f + c2f), fm, fp, pct(c3f, parts), km, kp, cpu, total,
           (double)total / (cpu * RATE), in_sleep_mark, sleep_pc, by_pc[P_READ],
           (unsigned long long)ticks_skipped_asleep,
           (unsigned long long)ticks_missed, med, p90);
    return 0;
}

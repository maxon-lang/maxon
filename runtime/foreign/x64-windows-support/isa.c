/* What compiled C reads to choose among the instructions of a processor, as cl does in a loop that it has vectorized:
 * the highest set of instructions that the processor and Windows have, and the bits of each. The initializer stands in
 * .CRT$XIB, so that the part runs it before every initializer of the library's own C. */

#include <intrin.h>

/* The values of <isa_availability.h>. */
#define ISA_X86 0
#define ISA_SSE2 1
#define ISA_SSE42 2
#define ISA_AVX 3
#define ISA_AVX2 5
#define ISA_AVX512 6

/* The bits that cpuid gives in ECX for leaf 1, and in EBX for leaf 7. */
#define LEAF_FEATURES 1
#define LEAF_EXTENDED_FEATURES 7
#define BIT(n) (1U << (n))
#define HAS_SSE42_AND_POPCNT (BIT(20) | BIT(23))
#define HAS_XSAVE_AND_AVX (BIT(27) | BIT(28))
#define HAS_AVX2 BIT(5)
#define HAS_AVX512_F_DQ_CD_BW_VL (BIT(16) | BIT(17) | BIT(28) | BIT(30) | BIT(31))

/* The state that Windows keeps for each thread, as xgetbv says: the registers of SSE and AVX, and those of AVX-512. */
#define KEEPS_AVX 0x06
#define KEEPS_AVX512 0xE6

int __isa_available = ISA_SSE2;
unsigned int __isa_enabled = BIT(ISA_X86) | BIT(ISA_SSE2);
unsigned long long __isa_inverted = ~(unsigned long long)(BIT(ISA_X86) | BIT(ISA_SSE2));
unsigned int __avx10_version = 0;
/* The kinds of processor that a string instruction is chosen for: none is claimed. */
int __favor = 0;
/* The sizes from which a fill is done another way: no fill reaches them. */
unsigned long long __memset_fast_string_threshold = ~0ULL;
unsigned long long __memset_nt_threshold = ~0ULL;

static void has(int isa)
{
    __isa_available = isa;
    __isa_enabled |= BIT(isa);
    __isa_inverted = ~(unsigned long long)__isa_enabled;
}

static int __cdecl find_instructions(void)
{
    int features[4];
    int extended[4];

    __cpuidex(features, 0, 0);
    int leaves = features[0];
    __cpuidex(features, LEAF_FEATURES, 0);
    if ((features[2] & HAS_SSE42_AND_POPCNT) != HAS_SSE42_AND_POPCNT) return 0;
    has(ISA_SSE42);

    if ((features[2] & HAS_XSAVE_AND_AVX) != HAS_XSAVE_AND_AVX) return 0;
    unsigned long long kept = _xgetbv(0);
    if ((kept & KEEPS_AVX) != KEEPS_AVX) return 0;
    has(ISA_AVX);

    if (leaves < LEAF_EXTENDED_FEATURES) return 0;
    __cpuidex(extended, LEAF_EXTENDED_FEATURES, 0);
    if (!(extended[1] & HAS_AVX2)) return 0;
    has(ISA_AVX2);

    if ((extended[1] & HAS_AVX512_F_DQ_CD_BW_VL) == HAS_AVX512_F_DQ_CD_BW_VL && (kept & KEEPS_AVX512) == KEEPS_AVX512)
        has(ISA_AVX512);
    return 0;
}

typedef int(__cdecl *status_initializer)(void);

#pragma section(".CRT$XIB", long, read)

/* Not static, or the compiler drops a pointer that nothing names. */
__declspec(allocate(".CRT$XIB")) const status_initializer __maxon_isa_initializer = find_instructions;

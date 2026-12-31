/* The tables of the static part of Visual C++'s standard library by which std::to_chars, std::from_chars and std::format
 * turn a float or a double into digits and back. Each is a table of powers of 2, 5 and 10, computed here from what its
 * entries are, by integers as long as they need, at the start of the part: the tables of the shortest digits and of a
 * fixed number of them are those of Ulf Adams' Ryu. cxxnames.txt gives each the name by which C++ asks for it. */

typedef unsigned int u32;
typedef unsigned long long u64;

#define LIMB_BITS 32
/* The longest number that is computed: 10 to the 1800th with the 120 bits below it, which is under 6,200 bits. */
#define LIMBS 200

typedef struct {
    u32 limb[LIMBS];
    int count; /* the limbs that are in use, of which the highest is not zero */
} big;

static void set(big *n, u64 value)
{
    n->count = 0;
    for (; value != 0; value >>= LIMB_BITS) n->limb[n->count++] = (u32)value;
}

static void assign(big *to, const big *from)
{
    for (int at = 0; at < from->count; at++) to->limb[at] = from->limb[at];
    to->count = from->count;
}

static u32 limb_at(const big *n, int at)
{
    return at >= 0 && at < n->count ? n->limb[at] : 0;
}

/* Word `at` of the number's 64-bit words, the lowest first. */
static u64 word(const big *n, int at)
{
    return limb_at(n, 2 * at) | (u64)limb_at(n, 2 * at + 1) << LIMB_BITS;
}

static void trim(big *n)
{
    while (n->count > 0 && n->limb[n->count - 1] == 0) n->count--;
}

static void times(big *n, u32 factor)
{
    u64 carried = 0;
    for (int at = 0; at < n->count; at++) {
        carried += (u64)n->limb[at] * factor;
        n->limb[at] = (u32)carried;
        carried >>= LIMB_BITS;
    }
    if (carried != 0) n->limb[n->count++] = (u32)carried;
}

static void add_one(big *n)
{
    for (int at = 0; at < n->count; at++)
        if (++n->limb[at] != 0) return;
    n->limb[n->count++] = 1;
}

/* Divides, and gives the remainder. */
static u32 divide(big *n, u32 divisor)
{
    u64 remainder = 0;
    for (int at = n->count - 1; at >= 0; at--) {
        u64 part = remainder << LIMB_BITS | n->limb[at];
        n->limb[at] = (u32)(part / divisor);
        remainder = part % divisor;
    }
    trim(n);
    return (u32)remainder;
}

/* The number shifted left by the bits, or right where they are negative. */
static void shifted(big *to, const big *from, int bits)
{
    int limbs = bits >= 0 ? bits / LIMB_BITS : -((-bits + LIMB_BITS - 1) / LIMB_BITS);
    int within = bits - limbs * LIMB_BITS;
    int count = from->count + limbs + 1;

    if (count < 0) count = 0;
    for (int at = 0; at < count; at++) {
        u64 pair = (u64)limb_at(from, at - limbs) << LIMB_BITS | limb_at(from, at - limbs - 1);
        to->limb[at] = (u32)(pair >> (LIMB_BITS - within));
    }
    to->count = count;
    trim(to);
}

static int is_below(const big *a, const big *b)
{
    if (a->count != b->count) return a->count < b->count;
    for (int at = a->count - 1; at >= 0; at--)
        if (a->limb[at] != b->limb[at]) return a->limb[at] < b->limb[at];
    return 0;
}

static void power_of_ten(big *n, u64 of, int tens)
{
    set(n, of);
    for (int at = 0; at < tens; at++) times(n, 10);
}

/* --- the shortest digits: powers of 5 to 121 or 122 bits, two words each --- */

#define POW5_INV_ENTRIES 292
#define POW5_ENTRIES 326
#define POW5_INV_BITS 122
#define POW5_BITS 121

u64 __maxon_double_pow5_inv[POW5_INV_ENTRIES][2];
u64 __maxon_double_pow5[POW5_ENTRIES][2];

/* The bits of 5 to the i-th. */
static int bits_of_power_of_five(int i)
{
    return (int)(((u32)i * 1217359) >> 19) + 1;
}

static void compute_powers_of_five(void)
{
    static big power;
    static big part;

    set(&power, 1);
    for (int i = 0; i < POW5_ENTRIES; i++) {
        shifted(&part, &power, POW5_BITS - bits_of_power_of_five(i));
        __maxon_double_pow5[i][0] = word(&part, 0);
        __maxon_double_pow5[i][1] = word(&part, 1);
        times(&power, 5);
    }

    /* The quotient of a power of 2 by 5 to the i-th, and one more. */
    static big one;
    set(&one, 1);
    for (int i = 0; i < POW5_INV_ENTRIES; i++) {
        shifted(&part, &one, bits_of_power_of_five(i) - 1 + POW5_INV_BITS);
        for (int at = 0; at < i; at++) divide(&part, 5);
        add_one(&part);
        __maxon_double_pow5_inv[i][0] = word(&part, 0);
        __maxon_double_pow5_inv[i][1] = word(&part, 1);
    }
}

/* --- a given number of digits: nine digits at a time, as three words each --- */

#define NINE_DIGITS 1000000000U
/* An entry is its number modulo 10 to the ninth shifted left by these bits. */
#define KEPT_BITS 136
#define EXPONENT_STEP 16
#define BLOCK_BITS 120

#define WHOLE_STEPS 64
#define WHOLE_ENTRIES 1224
#define FRACTION_STEPS 68
#define FRACTION_ENTRIES 3133
/* A number of a step is below 2 to these bits less 16 for each step: the mantissa of a double, the one of its bits that is
 * not stored, and one for the rounding. */
#define NUMBER_BITS 54

u64 __maxon_pow10_split[WHOLE_ENTRIES][3];
u64 __maxon_pow10_split_2[FRACTION_ENTRIES][3];

/* Writes the number modulo 10^9 * 2^136. */
static void keep_entry(u64 *entry, const big *n)
{
    static big high;

    shifted(&high, n, -KEPT_BITS);
    u32 nine = divide(&high, NINE_DIGITS);
    entry[0] = word(n, 0);
    entry[1] = word(n, 1);
    entry[2] = (word(n, 2) & 0xFF) | (u64)nine << (KEPT_BITS - 128);
}

/* The digits of the whole part: for each step of 16 bits of the exponent, a power of 2 over each power of 10^9, and one
 * more. */
static void compute_whole_blocks(void)
{
    static big one;
    static big quotient;
    static big entry;
    int next = 0;

    set(&one, 1);
    for (int step = 0; step < WHOLE_STEPS; step++) {
        /* The nine-digit blocks of the largest number of the step. */
        int blocks = ((EXPONENT_STEP * step * 78913 >> 18) + 1 + EXPONENT_STEP + 8) / 9;
        shifted(&quotient, &one, EXPONENT_STEP * step + BLOCK_BITS);
        for (int block = 0; block < blocks && next < WHOLE_ENTRIES; block++) {
            assign(&entry, &quotient);
            add_one(&entry);
            keep_entry(__maxon_pow10_split[next++], &entry);
            divide(&quotient, NINE_DIGITS);
        }
    }
}

/* The digits of the fraction: for each step, each power of 10^9 over a power of 2, from the first block in which a number
 * of the step, below 2^(54 - 16 * step), has a digit to the block that ends the decimal places of the smallest. */
static void compute_fraction_blocks(void)
{
    static big power;
    static big entry;
    int next = 0;

    for (int step = 0; step < FRACTION_STEPS; step++) {
        int above_the_point = EXPONENT_STEP * step - NUMBER_BITS;
        int first = above_the_point > 0 ? (above_the_point * 78913 >> 18) / 9 : 0;
        int end = (EXPONENT_STEP * (step + 1) + 8) / 9;

        set(&power, 1);
        for (int block = 0; block < end; block++) {
            times(&power, NINE_DIGITS);
            if (block < first) continue;
            shifted(&entry, &power, BLOCK_BITS - EXPONENT_STEP * step);
            keep_entry(__maxon_pow10_split_2[next++], &entry);
        }
    }
}

/* --- std::from_chars: each power of 10^10, its low limbs of zero left out --- */

#define LARGE_POWER_LIMBS 578

u32 __maxon_large_power_data[LARGE_POWER_LIMBS];

static void compute_large_powers(void)
{
    static big power;
    int next = 0;

    set(&power, 1);
    while (next < LARGE_POWER_LIMBS) {
        for (int ten = 0; ten < 10; ten++) times(&power, 10);
        int low = 0;
        while (power.limb[low] == 0) low++;
        for (int at = low; at < power.count && next < LARGE_POWER_LIMBS; at++)
            __maxon_large_power_data[next++] = power.limb[at];
    }
}

/* --- the general format: the greatest number of the type that is still written with each exponent --- */

/* A binary floating-point type: the bits of its mantissa that are stored, the bias of its exponent and the bits of its
 * greatest finite number. */
typedef struct {
    int mantissa_bits;
    int bias;
    u64 greatest;
} floating;

#define LOWEST_EXPONENT (-4)

static const floating float_type = {23, 127, 0x7F7FFFFFULL};
static const floating double_type = {52, 1023, 0x7FEFFFFFFFFFFFFFULL};

/* The bits of the greatest number of the type that is below numerator * 10^tens / 2^halves. */
static u64 greatest_below(const floating *type, u64 numerator, int tens, int halves)
{
    static big limit;
    static big scale;
    static big value;
    static big left;
    static big right;
    u64 low = 0;
    u64 high = type->greatest;

    power_of_ten(&limit, numerator, tens > 0 ? tens : 0);
    power_of_ten(&scale, 1, tens < 0 ? -tens : 0);
    while (low < high) {
        u64 bits = high - (high - low) / 2;
        u64 exponent_bits = bits >> type->mantissa_bits;
        u64 mantissa = bits & ((1ULL << type->mantissa_bits) - 1);
        int exponent = (exponent_bits != 0 ? (int)exponent_bits : 1) - type->bias - type->mantissa_bits + halves;
        if (exponent_bits != 0) mantissa |= 1ULL << type->mantissa_bits;

        /* value = scale * mantissa */
        assign(&value, &scale);
        times(&value, (u32)mantissa);
        assign(&left, &scale);
        times(&left, (u32)(mantissa >> LIMB_BITS));
        shifted(&right, &left, LIMB_BITS);
        u64 carried = 0;
        int count = value.count > right.count ? value.count : right.count;
        for (int at = 0; at < count; at++) {
            carried += (u64)limb_at(&value, at) + limb_at(&right, at);
            value.limb[at] = (u32)carried;
            carried >>= LIMB_BITS;
        }
        value.count = count;
        if (carried != 0) value.limb[value.count++] = (u32)carried;

        shifted(&left, &value, exponent > 0 ? exponent : 0);
        shifted(&right, &limit, exponent < 0 ? -exponent : 0);
        if (is_below(&left, &right)) low = bits;
        else high = bits - 1;
    }
    return low;
}

#define FLOAT_SPECIAL_DIGITS 7
#define FLOAT_SPECIAL 63
#define FLOAT_ORDINARY 44
#define DOUBLE_SPECIAL_DIGITS 15
#define DOUBLE_SPECIAL 195
#define DOUBLE_ORDINARY 314

u32 __maxon_float_special_x[FLOAT_SPECIAL];
u32 __maxon_float_ordinary_x[FLOAT_ORDINARY];
u64 __maxon_double_special_x[DOUBLE_SPECIAL];
u64 __maxon_double_ordinary_x[DOUBLE_ORDINARY];

/* A number of a given count of digits below 10 to the x is one below 10^x - 10^(x - digits) / 2, which is
 * (2 * 10^digits - 1) * 10^(x - digits) / 2. Past that count of digits the limit is 10^x itself. */
static void compute_general_limits(void)
{
    int float_next = 0;
    int double_next = 0;
    u64 ten_to_digits = 1;

    for (int digits = 1; digits <= DOUBLE_SPECIAL_DIGITS; digits++) {
        ten_to_digits *= 10;
        for (int at = 0; at < digits + 5; at++) {
            int tens = LOWEST_EXPONENT + at - digits;
            u64 numerator = 2 * ten_to_digits - 1;
            __maxon_double_special_x[double_next++] = greatest_below(&double_type, numerator, tens, 1);
            if (digits <= FLOAT_SPECIAL_DIGITS)
                __maxon_float_special_x[float_next++] = (u32)greatest_below(&float_type, numerator, tens, 1);
        }
    }
    for (int at = 0; at < DOUBLE_ORDINARY; at++)
        __maxon_double_ordinary_x[at] = greatest_below(&double_type, 1, LOWEST_EXPONENT + at, 0);
    for (int at = 0; at < FLOAT_ORDINARY; at++)
        __maxon_float_ordinary_x[at] = (u32)greatest_below(&float_type, 1, LOWEST_EXPONENT + at, 0);
}

static void __cdecl compute_tables(void)
{
    compute_powers_of_five();
    compute_whole_blocks();
    compute_fraction_blocks();
    compute_large_powers();
    compute_general_limits();
}

typedef void(__cdecl *initializer)(void);

#pragma section(".CRT$XCL", long, read)

/* Not static, or the compiler drops a pointer that nothing names. */
__declspec(allocate(".CRT$XCL")) const initializer __maxon_charconv_initializer = compute_tables;

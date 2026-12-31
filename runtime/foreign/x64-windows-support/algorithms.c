/* The functions of the static part of Visual C++'s standard library by which std::find, std::count, std::reverse,
 * std::string::find and the other algorithms reach elements of a trivial type. A name's number is the width of an element
 * in bytes, followed where the order of the values matters by i for signed, u for unsigned, or f and d for float and
 * double. Each is the plain loop of the algorithm that it stands for and gives what that algorithm gives. */

typedef signed char i8;
typedef unsigned char u8;
typedef short i16;
typedef unsigned short u16;
typedef int i32;
typedef unsigned int u32;
typedef long long i64;
typedef unsigned long long u64;

/* The position that the searches which give one give where nothing is found. */
#define NOT_FOUND (~0ULL)

#define BYTE_BITS 8

#define FOR_WIDTHS(X) X(1, u8) X(2, u16) X(4, u32) X(8, u64)
#define FOR_NARROW_WIDTHS(X) X(1, u8) X(2, u16)
#define FOR_INTEGERS(X) X(1i, i8) X(1u, u8) X(2i, i16) X(2u, u16) X(4i, i32) X(4u, u32) X(8i, i64) X(8u, u64)
#define FOR_NUMBERS(X) FOR_INTEGERS(X) X(f, float) X(d, double)

#define SEARCHES(N, T)                                                                                                     \
    const void *__std_find_trivial_##N(const void *first, const void *last, T value)                                       \
    {                                                                                                                      \
        const T *at = first;                                                                                               \
        while (at != last && *at != value) at++;                                                                           \
        return at;                                                                                                         \
    }                                                                                                                      \
                                                                                                                           \
    const void *__std_find_trivial_unsized_##N(const void *first, T value)                                                 \
    {                                                                                                                      \
        const T *at = first;                                                                                               \
        while (*at != value) at++;                                                                                         \
        return at;                                                                                                         \
    }                                                                                                                      \
                                                                                                                           \
    const void *__std_find_last_trivial_##N(const void *first, const void *last, T value)                                  \
    {                                                                                                                      \
        for (const T *at = last; at != first;)                                                                             \
            if (*--at == value) return at;                                                                                 \
        return last;                                                                                                       \
    }                                                                                                                      \
                                                                                                                           \
    const void *__std_find_not_ch_##N(const void *first, const void *last, T value)                                        \
    {                                                                                                                      \
        const T *at = first;                                                                                               \
        while (at != last && *at == value) at++;                                                                           \
        return at;                                                                                                         \
    }                                                                                                                      \
                                                                                                                           \
    u64 __std_find_last_not_ch_pos_##N(const void *first, const void *last, T value)                                       \
    {                                                                                                                      \
        const T *start = first;                                                                                            \
        for (const T *at = last; at != start;)                                                                             \
            if (*--at != value) return at - start;                                                                         \
        return NOT_FOUND;                                                                                                  \
    }                                                                                                                      \
                                                                                                                           \
    u64 __std_count_trivial_##N(const void *first, const void *last, T value)                                              \
    {                                                                                                                      \
        u64 count = 0;                                                                                                     \
        for (const T *at = first; at != last; at++) count += *at == value;                                                  \
        return count;                                                                                                      \
    }                                                                                                                      \
                                                                                                                           \
    const void *__std_adjacent_find_##N(const void *first, const void *last)                                               \
    {                                                                                                                      \
        const T *at = first;                                                                                               \
        if (at == last) return last;                                                                                       \
        for (; at + 1 != last; at++)                                                                                       \
            if (at[0] == at[1]) return at;                                                                                 \
        return last;                                                                                                       \
    }                                                                                                                      \
                                                                                                                           \
    const void *__std_search_n_##N(const void *first, const void *last, u64 count, T value)                                \
    {                                                                                                                      \
        u64 found = 0;                                                                                                     \
        if (count == 0) return first;                                                                                      \
        for (const T *at = first; at != last; at++) {                                                                      \
            found = *at == value ? found + 1 : 0;                                                                          \
            if (found == count) return at + 1 - count;                                                                     \
        }                                                                                                                  \
        return last;                                                                                                       \
    }                                                                                                                      \
                                                                                                                           \
    static int among_##N(T value, const T *set, u64 count)                                                                 \
    {                                                                                                                      \
        for (u64 at = 0; at < count; at++)                                                                                 \
            if (set[at] == value) return 1;                                                                                \
        return 0;                                                                                                          \
    }                                                                                                                      \
                                                                                                                           \
    const void *__std_find_first_of_trivial_##N(const void *first, const void *last, const void *set, const void *set_end) \
    {                                                                                                                      \
        const T *at = first;                                                                                               \
        u64 count = (const T *)set_end - (const T *)set;                                                                   \
        while (at != last && !among_##N(*at, set, count)) at++;                                                            \
        return at;                                                                                                         \
    }                                                                                                                      \
                                                                                                                           \
    u64 __std_find_first_of_trivial_pos_##N(const void *text, u64 length, const void *set, u64 count)                      \
    {                                                                                                                      \
        const T *units = text;                                                                                             \
        for (u64 at = 0; at < length; at++)                                                                                \
            if (among_##N(units[at], set, count)) return at;                                                               \
        return NOT_FOUND;                                                                                                  \
    }                                                                                                                      \
                                                                                                                           \
    static int matches_##N(const T *at, const T *sought, u64 count)                                                        \
    {                                                                                                                      \
        for (u64 i = 0; i < count; i++)                                                                                    \
            if (at[i] != sought[i]) return 0;                                                                              \
        return 1;                                                                                                          \
    }                                                                                                                      \
                                                                                                                           \
    const void *__std_search_##N(const void *first, const void *last, const void *sought, u64 count)                       \
    {                                                                                                                      \
        const T *start = first;                                                                                            \
        u64 length = (const T *)last - start;                                                                              \
        for (u64 at = 0; count <= length && at <= length - count; at++)                                                    \
            if (matches_##N(start + at, sought, count)) return start + at;                                                 \
        return last;                                                                                                       \
    }                                                                                                                      \
                                                                                                                           \
    const void *__std_find_end_##N(const void *first, const void *last, const void *sought, u64 count)                     \
    {                                                                                                                      \
        const T *start = first;                                                                                            \
        u64 length = (const T *)last - start;                                                                              \
        if (count == 0 || count > length) return last;                                                                     \
        for (u64 at = length - count + 1; at-- > 0;)                                                                       \
            if (matches_##N(start + at, sought, count)) return start + at;                                                 \
        return last;                                                                                                       \
    }                                                                                                                      \
                                                                                                                           \
    u64 __std_mismatch_##N(const void *one, const void *other, u64 count)                                                  \
    {                                                                                                                      \
        const T *a = one;                                                                                                  \
        const T *b = other;                                                                                                \
        u64 at = 0;                                                                                                        \
        while (at < count && a[at] == b[at]) at++;                                                                         \
        return at;                                                                                                         \
    }

#define MOVES(N, T)                                                                                                        \
    void __std_reverse_trivially_swappable_##N(void *first, void *last)                                                    \
    {                                                                                                                      \
        T *low = first;                                                                                                    \
        T *high = last;                                                                                                    \
        while (low < high && low < --high) {                                                                               \
            T kept = *low;                                                                                                 \
            *low++ = *high;                                                                                                \
            *high = kept;                                                                                                  \
        }                                                                                                                  \
    }                                                                                                                      \
                                                                                                                           \
    void __std_reverse_copy_trivially_copyable_##N(const void *first, const void *last, void *to)                          \
    {                                                                                                                      \
        T *out = to;                                                                                                       \
        for (const T *at = last; at != first;) *out++ = *--at;                                                             \
    }                                                                                                                      \
                                                                                                                           \
    void __std_replace_copy_##N(const void *first, const void *last, void *to, T old, T fresh)                             \
    {                                                                                                                      \
        T *out = to;                                                                                                       \
        for (const T *at = first; at != last; at++) *out++ = *at == old ? fresh : *at;                                     \
    }                                                                                                                      \
                                                                                                                           \
    void *__std_remove_copy_##N(const void *first, const void *last, void *to, T value)                                    \
    {                                                                                                                      \
        T *out = to;                                                                                                       \
        for (const T *at = first; at != last; at++)                                                                        \
            if (*at != value) *out++ = *at;                                                                                \
        return out;                                                                                                        \
    }                                                                                                                      \
                                                                                                                           \
    void *__std_remove_##N(void *first, void *last, T value)                                                               \
    {                                                                                                                      \
        return __std_remove_copy_##N(first, last, first, value);                                                           \
    }                                                                                                                      \
                                                                                                                           \
    void *__std_unique_copy_##N(const void *first, const void *last, void *to)                                             \
    {                                                                                                                      \
        const T *at = first;                                                                                               \
        T *out = to;                                                                                                       \
        if (at == last) return out;                                                                                        \
        T kept = *at;                                                                                                      \
        *out++ = kept;                                                                                                     \
        while (++at != last)                                                                                               \
            if (*at != kept) *out++ = kept = *at;                                                                          \
        return out;                                                                                                        \
    }                                                                                                                      \
                                                                                                                           \
    void *__std_unique_##N(void *first, void *last)                                                                        \
    {                                                                                                                      \
        return __std_unique_copy_##N(first, last, first);                                                                  \
    }

#define REPLACES(N, T)                                                                                                     \
    void __std_replace_##N(void *first, void *last, T old, T fresh)                                                        \
    {                                                                                                                      \
        __std_replace_copy_##N(first, last, first, old, fresh);                                                            \
    }

/* The searches for a unit of a string that is in a set, or that is not, which std::basic_string has for these widths. */
#define STRING_SETS(N, T)                                                                                                  \
    u64 __std_find_last_of_trivial_pos_##N(const void *text, u64 length, const void *set, u64 count)                       \
    {                                                                                                                      \
        const T *units = text;                                                                                             \
        for (u64 at = length; at-- > 0;)                                                                                   \
            if (among_##N(units[at], set, count)) return at;                                                               \
        return NOT_FOUND;                                                                                                  \
    }                                                                                                                      \
                                                                                                                           \
    u64 __std_find_first_not_of_trivial_pos_##N(const void *text, u64 length, const void *set, u64 count)                  \
    {                                                                                                                      \
        const T *units = text;                                                                                             \
        for (u64 at = 0; at < length; at++)                                                                                \
            if (!among_##N(units[at], set, count)) return at;                                                              \
        return NOT_FOUND;                                                                                                  \
    }                                                                                                                      \
                                                                                                                           \
    u64 __std_find_last_not_of_trivial_pos_##N(const void *text, u64 length, const void *set, u64 count)                   \
    {                                                                                                                      \
        const T *units = text;                                                                                             \
        for (u64 at = length; at-- > 0;)                                                                                   \
            if (!among_##N(units[at], set, count)) return at;                                                              \
        return NOT_FOUND;                                                                                                  \
    }

/* std::min_element gives the first of the smallest, std::max_element the first of the greatest, std::minmax_element the
 * first of the smallest and the last of the greatest. std::min, std::max and std::minmax of a list give values, of which
 * the first of equal ones is given. */
#define EXTREMES(S, T)                                                                                                     \
    const void *__std_min_element_##S(const void *first, const void *last)                                                 \
    {                                                                                                                      \
        const T *best = first;                                                                                             \
        for (const T *at = first; at != last; at++)                                                                        \
            if (*at < *best) best = at;                                                                                    \
        return best;                                                                                                       \
    }                                                                                                                      \
                                                                                                                           \
    const void *__std_max_element_##S(const void *first, const void *last)                                                 \
    {                                                                                                                      \
        const T *best = first;                                                                                             \
        for (const T *at = first; at != last; at++)                                                                        \
            if (*best < *at) best = at;                                                                                    \
        return best;                                                                                                       \
    }                                                                                                                      \
                                                                                                                           \
    element_pair __std_minmax_element_##S(const void *first, const void *last)                                             \
    {                                                                                                                      \
        const T *low = first;                                                                                              \
        const T *high = first;                                                                                             \
        for (const T *at = first; at != last; at++) {                                                                      \
            if (*at < *low) low = at;                                                                                      \
            if (!(*at < *high)) high = at;                                                                                 \
        }                                                                                                                  \
        element_pair found = {low, high};                                                                                  \
        return found;                                                                                                      \
    }                                                                                                                      \
                                                                                                                           \
    T __std_min_##S(const void *first, const void *last)                                                                   \
    {                                                                                                                      \
        return *(const T *)__std_min_element_##S(first, last);                                                             \
    }                                                                                                                      \
                                                                                                                           \
    T __std_max_##S(const void *first, const void *last)                                                                   \
    {                                                                                                                      \
        return *(const T *)__std_max_element_##S(first, last);                                                             \
    }                                                                                                                      \
                                                                                                                           \
    typedef struct {                                                                                                       \
        T min;                                                                                                             \
        T max;                                                                                                             \
    } values_##S;                                                                                                          \
                                                                                                                           \
    values_##S __std_minmax_##S(const void *first, const void *last)                                                       \
    {                                                                                                                      \
        values_##S found = {__std_min_##S(first, last), __std_max_##S(first, last)};                                       \
        return found;                                                                                                      \
    }                                                                                                                      \
                                                                                                                           \
    const void *__std_is_sorted_until_##S(const void *first, const void *last, _Bool greater)                              \
    {                                                                                                                      \
        const T *at = first;                                                                                               \
        if (at == last) return last;                                                                                       \
        while (++at != last)                                                                                               \
            if (greater ? at[-1] < at[0] : at[0] < at[-1]) return at;                                                      \
        return last;                                                                                                       \
    }

/* The forms whose elements are told apart by an argument, which an older header calls. */
#define BY_SIGN(N, what, type)                                                                                             \
    type __std_##what##_##N(const void *first, const void *last, _Bool is_signed)                                          \
    {                                                                                                                      \
        return is_signed ? __std_##what##_##N##i(first, last) : __std_##what##_##N##u(first, last);                        \
    }

#define OF_FLOATING(S, what, type)                                                                                         \
    type __std_##what##_##S##_(const void *first, const void *last)                                                        \
    {                                                                                                                      \
        return __std_##what##_##S(first, last);                                                                            \
    }

#define INCLUDES(S, T)                                                                                                     \
    _Bool __std_includes_less_##S(const void *first, const void *last, const void *sought, const void *sought_end)         \
    {                                                                                                                      \
        const T *at = first;                                                                                               \
        for (const T *wanted = sought; wanted != sought_end; wanted++, at++) {                                             \
            while (at != last && *at < *wanted) at++;                                                                      \
            if (at == last || *wanted < *at) return 0;                                                                     \
        }                                                                                                                  \
        return 1;                                                                                                          \
    }

typedef struct {
    const void *min;
    const void *max;
} element_pair;

FOR_WIDTHS(SEARCHES)
FOR_WIDTHS(MOVES)
FOR_NARROW_WIDTHS(STRING_SETS)
REPLACES(4, u32)
REPLACES(8, u64)

FOR_NUMBERS(EXTREMES)
BY_SIGN(1, min_element, const void *)
BY_SIGN(2, min_element, const void *)
BY_SIGN(4, min_element, const void *)
BY_SIGN(8, min_element, const void *)
BY_SIGN(1, max_element, const void *)
BY_SIGN(2, max_element, const void *)
BY_SIGN(4, max_element, const void *)
BY_SIGN(8, max_element, const void *)
BY_SIGN(1, minmax_element, element_pair)
BY_SIGN(2, minmax_element, element_pair)
BY_SIGN(4, minmax_element, element_pair)
BY_SIGN(8, minmax_element, element_pair)
OF_FLOATING(f, min_element, const void *)
OF_FLOATING(d, min_element, const void *)
OF_FLOATING(f, max_element, const void *)
OF_FLOATING(d, max_element, const void *)
OF_FLOATING(f, minmax_element, element_pair)
OF_FLOATING(d, minmax_element, element_pair)

FOR_INTEGERS(INCLUDES)

static void reverse_bytes(u8 *low, u8 *high)
{
    __std_reverse_trivially_swappable_1(low, high);
}

void __std_rotate(void *first, void *middle, void *last)
{
    reverse_bytes(first, middle);
    reverse_bytes(middle, last);
    reverse_bytes(first, last);
}

void *__std_swap_ranges_trivially_swappable(void *first, void *last, void *other)
{
    u8 *at = first;
    u8 *with = other;
    while (at != last) {
        u8 kept = *at;
        *at++ = *with;
        *with++ = kept;
    }
    return with;
}

void __std_swap_ranges_trivially_swappable_noalias(void *first, void *last, void *other)
{
    __std_swap_ranges_trivially_swappable(first, last, other);
}

/* std::bitset writes its highest bit first and reads a text's last character into its lowest. */
#define BITSET_TEXT(N, T)                                                                                                  \
    void __std_bitset_to_string_##N(T *to, const void *bits, u64 count, T zero, T one)                                     \
    {                                                                                                                      \
        const u8 *bytes = bits;                                                                                            \
        for (u64 at = 0; at < count; at++) {                                                                               \
            u64 bit = count - 1 - at;                                                                                      \
            to[at] = (bytes[bit / BYTE_BITS] >> (bit % BYTE_BITS)) & 1 ? one : zero;                                       \
        }                                                                                                                  \
    }                                                                                                                      \
                                                                                                                           \
    _Bool __std_bitset_from_string_##N(void *to, const T *text, u64 bytes, u64 bits, u64 length, T zero, T one)            \
    {                                                                                                                      \
        u8 *out = to;                                                                                                      \
        u64 taken = length <= bits ? length : bits;                                                                        \
        for (u64 at = 0; at < bytes; at++) out[at] = 0;                                                                    \
        for (u64 at = 0; at < length; at++)                                                                                \
            if (text[at] != zero && text[at] != one) return 0;                                                             \
        for (u64 bit = 0; bit < taken; bit++)                                                                              \
            if (text[taken - 1 - bit] == one) out[bit / BYTE_BITS] |= (u8)(1 << (bit % BYTE_BITS));                        \
        return 1;                                                                                                          \
    }

BITSET_TEXT(1, char)
BITSET_TEXT(2, u16)

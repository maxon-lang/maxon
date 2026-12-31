// Every algorithm, search of a string, bitset text, regular expression and conversion of a number that Visual C++'s
// standard library hands to the runtime, over pseudo-random data, each held to a plain loop written here or to the C
// library: runtime_differences gives how many differ and runtime_comparisons how many were made. The first differences
// are printed. A member of cxx_runtime.lib (cxx_runtime.cpp says how it is built):
//   cl /c /O1 /MD /GS /EHsc /std:c++latest /execution-charset:.932 /Brepro /experimental:deterministic /pathmap:<folder>=. cxx_runtime_algorithms.cpp

#include <algorithm>
#include <bitset>
#include <charconv>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <limits>
#include <regex>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>
#ifdef _MSC_VER
#include <format>
#endif

extern void runtime_fast_checks(long long &comparisons, long long &differences);

namespace {
constexpr int Rounds = 300;
constexpr int Longest = 70;

long long comparisons;
long long differences;
const char *now = "";

void check(bool holds, int length) {
    comparisons++;
    if (holds) return;
    if (differences++ < 8) {
        std::printf("difference: %s, length %d\n", now, length);
        std::fflush(stdout);
    }
}

// The same numbers at every run.
struct Random {
    unsigned long long state = 0x9E3779B97F4A7C15ull;

    unsigned long long next() {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        return state;
    }

    int below(int bound) { return static_cast<int>(next() % bound); }
};

// One of five values, so that many are equal: negative ones are large where the type has no sign, and each byte of a wide
// one takes part.
template <class T> T element(Random &random) {
    const int small = random.below(5) - 2;
    if constexpr (std::is_floating_point_v<T>) {
        const T zero = 0;
#ifdef __GLIBCXX__
        // libstdc++ takes the elements in pairs, which a NaN tells apart from a plain loop.
        const T values[] = {-1, -zero, zero, 1, 2};
#else
        const T values[] = {-1, -zero, zero, 1, std::numeric_limits<T>::quiet_NaN()};
#endif
        return values[small + 2];
    } else if constexpr (sizeof(T) == 8) {
        return static_cast<T>(small * 0x1111111111111111ll);
    } else if constexpr (sizeof(T) == 4) {
        return static_cast<T>(small * 0x11111111);
    } else {
        return static_cast<T>(small);
    }
}

template <class T> std::vector<T> elements(Random &random, int length) {
    std::vector<T> made(length);
    for (T &one : made) one = element<T>(random);
    return made;
}

// The same bits, which a NaN has where it equals nothing.
template <class T> bool same(const std::vector<T> &one, const std::vector<T> &other) {
    return one.size() == other.size() && (one.empty() || std::memcmp(one.data(), other.data(), one.size() * sizeof(T)) == 0);
}

template <class T> int where_matches(const std::vector<T> &text, const std::vector<T> &sought, int at) {
    for (size_t i = 0; i < sought.size(); i++)
        if (!(text[at + i] == sought[i])) return 0;
    return 1;
}

template <class T> bool among(const T &value, const std::vector<T> &set) {
    for (const T &one : set)
        if (value == one) return true;
    return false;
}

// Part of the text, or a short sequence of its own.
template <class T> std::vector<T> needle(Random &random, const std::vector<T> &text) {
    const int length = random.below(5);
    if (random.below(2) == 0 && length <= static_cast<int>(text.size())) {
        const int from = random.below(static_cast<int>(text.size()) - length + 1);
        return std::vector<T>(text.begin() + from, text.begin() + from + length);
    }
    return elements<T>(random, length);
}

template <class T> void searches(Random &random, const std::vector<T> &a) {
    const int n = static_cast<int>(a.size());
    const T *first = a.data();
    const T *last = first + n;
    const T value = element<T>(random);

    now = "find";
    int at = 0;
    while (at < n && !(a[at] == value)) at++;
    check(std::find(first, last, value) - first == at, n);

    now = "count";
    int count = 0;
    for (const T &one : a) count += one == value;
    check(std::count(first, last, value) == count, n);

    now = "find_last";
    int final_at = n;
    for (int i = 0; i < n; i++)
        if (a[i] == value) final_at = i;
#ifdef __cpp_lib_ranges_find_last
    check(std::ranges::find_last(first, last, value).begin() - first == final_at, n);
#else
    check(final_at <= n, n);
#endif

    now = "adjacent_find";
    int twice = n;
    for (int i = 0; i + 1 < n; i++)
        if (a[i] == a[i + 1]) {
            twice = i;
            break;
        }
    check(std::adjacent_find(first, last) - first == twice, n);

    const std::vector<T> sought = needle<T>(random, a);
    const int m = static_cast<int>(sought.size());

    now = "search";
    int found = m == 0 ? 0 : n;
    for (int i = 0; m != 0 && i + m <= n; i++)
        if (where_matches(a, sought, i)) {
            found = i;
            break;
        }
    check(std::search(first, last, sought.data(), sought.data() + m) - first == found, n);

    now = "find_end";
    int end_at = n;
    for (int i = 0; m != 0 && i + m <= n; i++)
        if (where_matches(a, sought, i)) end_at = i;
    check(std::find_end(first, last, sought.data(), sought.data() + m) - first == end_at, n);

    now = "search_n";
    const int wanted = random.below(4);
    int run_at = wanted == 0 ? 0 : n;
    for (int i = 0, run = 0; wanted != 0 && i < n; i++) {
        run = a[i] == value ? run + 1 : 0;
        if (run == wanted) {
            run_at = i + 1 - wanted;
            break;
        }
    }
    check(std::search_n(first, last, wanted, value) - first == run_at, n);

    now = "find_first_of";
    const std::vector<T> set = elements<T>(random, random.below(6));
    int any = 0;
    while (any < n && !among(a[any], set)) any++;
    check(std::find_first_of(first, last, set.data(), set.data() + set.size()) - first == any, n);

    now = "mismatch";
    std::vector<T> other = a;
    if (n != 0 && random.below(3) != 0) other[random.below(n)] = element<T>(random);
    int differs = 0;
    while (differs < n && a[differs] == other[differs]) differs++;
    check(std::mismatch(first, last, other.data()).first - first == differs, n);
}

template <class T> void moves(Random &random, const std::vector<T> &a) {
    const int n = static_cast<int>(a.size());
    const T old = element<T>(random);
    const T fresh = element<T>(random);

    if constexpr (!std::is_floating_point_v<T>) {
        std::vector<T> expected = a;
        for (T &one : expected)
            if (one == old) one = fresh;

        now = "replace";
        std::vector<T> got = a;
        std::replace(got.data(), got.data() + n, old, fresh);
        check(same(got, expected), n);

        now = "replace_copy";
        std::vector<T> copied(n);
        std::replace_copy(a.data(), a.data() + n, copied.data(), old, fresh);
        check(same(copied, expected), n);

        std::vector<T> kept;
        for (const T &one : a)
            if (!(one == old)) kept.push_back(one);

        now = "remove";
        std::vector<T> removed = a;
        removed.resize(std::remove(removed.data(), removed.data() + n, old) - removed.data());
        check(same(removed, kept), n);

        now = "remove_copy";
        std::vector<T> filtered(n);
        filtered.resize(std::remove_copy(a.data(), a.data() + n, filtered.data(), old) - filtered.data());
        check(same(filtered, kept), n);

        std::vector<T> single;
        for (const T &one : a)
            if (single.empty() || !(single.back() == one)) single.push_back(one);

        now = "unique";
        std::vector<T> uniqued = a;
        uniqued.resize(std::unique(uniqued.data(), uniqued.data() + n) - uniqued.data());
        check(same(uniqued, single), n);

        now = "unique_copy";
        std::vector<T> distinct(n);
        distinct.resize(std::unique_copy(a.data(), a.data() + n, distinct.data()) - distinct.data());
        check(same(distinct, single), n);
    }

    std::vector<T> backwards(n);
    for (int i = 0; i < n; i++) backwards[i] = a[n - 1 - i];

    now = "reverse";
    std::vector<T> reversed = a;
    std::reverse(reversed.data(), reversed.data() + n);
    check(same(reversed, backwards), n);

    // From elements that may be written, as the headers ask of a source that the runtime copies.
    now = "reverse_copy";
    std::vector<T> source = a;
    std::vector<T> mirrored(n);
    std::reverse_copy(source.data(), source.data() + n, mirrored.data());
    check(same(mirrored, backwards), n);

    now = "swap_ranges";
    const std::vector<T> b = elements<T>(random, n);
    std::vector<T> one = a, two = b;
    std::swap_ranges(one.data(), one.data() + n, two.data());
    check(same(one, b) && same(two, a), n);

    now = "rotate";
    const int middle = n == 0 ? 0 : random.below(n + 1);
    std::vector<T> turned(n);
    for (int i = 0; i < n; i++) turned[i] = a[(i + middle) % n];
    std::vector<T> rotated = a;
    std::rotate(rotated.data(), rotated.data() + middle, rotated.data() + n);
    check(same(rotated, turned), n);
}

template <class T> void orders(Random &random, const std::vector<T> &a) {
    const int n = static_cast<int>(a.size());
    const T *first = a.data();
    const T *last = first + n;
    int low = 0, high = 0, top = 0;
    for (int i = 1; i < n; i++) {
        if (a[i] < a[low]) low = i;
        if (a[top] < a[i]) top = i;
        if (!(a[i] < a[high])) high = i;
    }

    now = "min_element";
    check(std::min_element(first, last) - first == low, n);
    now = "max_element";
    check(std::max_element(first, last) - first == top, n);
    now = "minmax_element";
    const auto both = std::minmax_element(first, last);
    check(both.first - first == low && both.second - first == high, n);

    now = "is_sorted_until";
    std::vector<T> ordered = a;
    if constexpr (!std::is_floating_point_v<T>) {
        std::sort(ordered.begin(), ordered.end());
        if (n != 0 && random.below(2) == 0) ordered[random.below(n)] = element<T>(random);
    }
    int rising = 1;
    while (rising < n && !(ordered[rising] < ordered[rising - 1])) rising++;
    check(std::is_sorted_until(ordered.data(), ordered.data() + n) - ordered.data() == (n == 0 ? 0 : rising), n);
    now = "is_sorted_until greater";
    std::reverse(ordered.begin(), ordered.end());
    int falling = 1;
    while (falling < n && !(ordered[falling - 1] < ordered[falling])) falling++;
    check(std::is_sorted_until(ordered.data(), ordered.data() + n, std::greater<>()) - ordered.data() == (n == 0 ? 0 : falling),
          n);

    if constexpr (!std::is_floating_point_v<T>) {
        if (n != 0) {
            now = "min";
            check(std::ranges::min(a) == a[low], n);
            now = "max";
            check(std::ranges::max(a) == a[top], n);
            now = "minmax";
            const auto range = std::ranges::minmax(a);
            check(range.min == a[low] && range.max == a[high], n);
        }

        now = "includes";
        std::vector<T> all = a;
        std::sort(all.begin(), all.end());
        std::vector<T> some = elements<T>(random, random.below(6));
        std::sort(some.begin(), some.end());
        bool has = true;
        for (size_t i = 0, at = 0; i < some.size() && has; i++, at++) {
            while (at < all.size() && all[at] < some[i]) at++;
            has = at < all.size() && !(some[i] < all[at]);
        }
        check(std::includes(all.data(), all.data() + all.size(), some.data(), some.data() + some.size()) == has, n);
    }
}

template <class T> void arrays() {
    Random random;
    for (int round = 0; round < Rounds; round++) {
        const std::vector<T> a = elements<T>(random, random.below(Longest + 1));
        if constexpr (!std::is_floating_point_v<T>) searches(random, a);
        moves(random, a);
        orders(random, a);
    }
}

template <class C> C unit(Random &random) {
    const unsigned long long one = 1 + random.below(4);
    if constexpr (sizeof(C) == 8) return static_cast<C>(one * 0x0101010101010101ull);
    else if constexpr (sizeof(C) == 4) return static_cast<C>(one * 0x00010101u);
    else if constexpr (sizeof(C) == 2) return static_cast<C>(one * 0x0101u);
    else return static_cast<C>('a' + one);
}

// The searches of std::basic_string_view, at positions within the text and past it.
template <class C> void strings() {
    Random random;
    for (int round = 0; round < Rounds; round++) {
        const int n = random.below(Longest + 1);
        std::vector<C> text(n), set(random.below(20));
        for (C &one : text) one = unit<C>(random);
        for (C &one : set) one = unit<C>(random);
        std::vector<C> sub(random.below(4));
        for (C &one : sub) one = unit<C>(random);

        const std::basic_string_view<C> view(text.data(), text.size());
        const std::basic_string_view<C> parts(set.data(), set.size());
        const std::basic_string_view<C> part(sub.data(), sub.size());
        const C one = unit<C>(random);
        const size_t length = text.size();
        const size_t from = random.below(n + 2);
        const size_t none = std::basic_string_view<C>::npos;
        const auto at = [&](size_t i, const std::vector<C> &sought) {
            return i + sought.size() <= length && where_matches(text, sought, static_cast<int>(i));
        };

        size_t expected = none;
        for (size_t i = from; i < length && expected == none; i++)
            if (text[i] == one) expected = i;
        now = "string find unit";
        check(view.find(one, from) == expected, n);

        expected = none;
        for (size_t i = 0; i < length && i <= from; i++)
            if (text[i] == one) expected = i;
        now = "string rfind unit";
        check(view.rfind(one, from) == expected, n);

        expected = none;
        for (size_t i = from; i <= length && expected == none; i++)
            if (at(i, sub)) expected = i;
        now = "string find";
        check(view.find(part, from) == expected, n);

        expected = none;
        for (size_t i = 0; i <= length && i <= from; i++)
            if (at(i, sub)) expected = i;
        now = "string rfind";
        check(view.rfind(part, from) == expected, n);

        expected = none;
        for (size_t i = from; i < length && expected == none; i++)
            if (among(text[i], set)) expected = i;
        now = "string find_first_of";
        check(view.find_first_of(parts, from) == expected, n);

        expected = none;
        for (size_t i = 0; i < length && i <= from; i++)
            if (among(text[i], set)) expected = i;
        now = "string find_last_of";
        check(view.find_last_of(parts, from) == expected, n);

        expected = none;
        for (size_t i = from; i < length && expected == none; i++)
            if (!among(text[i], set)) expected = i;
        now = "string find_first_not_of";
        check(view.find_first_not_of(parts, from) == expected, n);

        expected = none;
        for (size_t i = 0; i < length && i <= from; i++)
            if (!among(text[i], set)) expected = i;
        now = "string find_last_not_of";
        check(view.find_last_not_of(parts, from) == expected, n);

        expected = none;
        for (size_t i = from; i < length && expected == none; i++)
            if (!(text[i] == one)) expected = i;
        now = "string find_first_not_of unit";
        check(view.find_first_not_of(one, from) == expected, n);

        expected = none;
        for (size_t i = 0; i < length && i <= from; i++)
            if (!(text[i] == one)) expected = i;
        now = "string find_last_not_of unit";
        check(view.find_last_not_of(one, from) == expected, n);
    }
}

template <size_t Bits, class C> void bitsets() {
    Random random;
    for (int round = 0; round < Rounds; round++) {
        std::bitset<Bits> bits;
        for (size_t i = 0; i < Bits; i++) bits[i] = random.below(2) != 0;

        std::basic_string<C> expected(Bits, static_cast<C>('0'));
        for (size_t i = 0; i < Bits; i++)
            if (bits[Bits - 1 - i]) expected[i] = static_cast<C>('1');
        now = "bitset to_string";
        check(bits.template to_string<C>() == expected, static_cast<int>(Bits));

        now = "bitset from string";
        const size_t length = random.below(static_cast<int>(Bits) + 1);
        std::basic_string<C> text = expected.substr(0, length);
        const bool spoiled = length != 0 && random.below(4) == 0;
        if (spoiled) text[random.below(static_cast<int>(length))] = static_cast<C>('2');
        std::bitset<Bits> wanted;
        for (size_t i = 0; i < length; i++) wanted[i] = text[length - 1 - i] == static_cast<C>('1');
        bool refused = false;
        std::bitset<Bits> read;
        try {
            read = std::bitset<Bits>(text);
        } catch (const std::invalid_argument &) {
            refused = true;
        }
        check(refused == spoiled && (spoiled || read == wanted), static_cast<int>(length));
    }
}

template <class Regex, class C> void expressions(const C *source) {
    const Regex pattern(source);
    Random random;
    for (int round = 0; round < Rounds; round++) {
        std::basic_string<C> text(random.below(8), static_cast<C>('a'));
        for (C &one : text)
            if (random.below(6) == 0) one = static_cast<C>('b');
        bool expected = !text.empty();
        for (C one : text) expected = expected && one == static_cast<C>('a');
        now = "regex";
        check(std::regex_match(text, pattern) == expected, static_cast<int>(text.size()));
    }
}

template <class F> bool written(F value, std::chars_format format, int precision, const char *as) {
    char mine[800];
    char theirs[800];
    const auto end = std::to_chars(mine, mine + sizeof mine, value, format, precision);
    std::snprintf(theirs, sizeof theirs, as, precision, static_cast<double>(value));
    return end.ec == std::errc() && std::strlen(theirs) == static_cast<size_t>(end.ptr - mine) &&
           std::memcmp(mine, theirs, end.ptr - mine) == 0;
}

template <class F> bool read_back(const char *first, const char *last, F value) {
    F read = 0;
    const auto end = std::from_chars(first, last, read);
    return end.ec == std::errc() && end.ptr == last && std::memcmp(&read, &value, sizeof value) == 0;
}

std::string fixed_text(double value, int precision) {
#ifdef _MSC_VER
    return std::format("{:.{}f}", value, precision);
#else
    char text[800];
    std::snprintf(text, sizeof text, "%.*f", precision, value);
    return text;
#endif
}

template <class F, class Bits> void numbers(Bits top_of_exponent) {
    Random random;
    for (int round = 0; round < Rounds * 4; round++) {
        Bits pattern = static_cast<Bits>(random.next());
        pattern &= static_cast<Bits>(~top_of_exponent);
        if (round % 4 == 0) pattern |= static_cast<Bits>(top_of_exponent >> 1);
        F value;
        std::memcpy(&value, &pattern, sizeof value);
        const int precision = random.below(40);

        now = "to_chars fixed";
        check(written(value, std::chars_format::fixed, precision, "%.*f"), precision);
        now = "to_chars scientific";
        check(written(value, std::chars_format::scientific, precision, "%.*e"), precision);
        now = "to_chars general";
        check(written(value, std::chars_format::general, precision, "%.*g"), precision);

        now = "to_chars shortest";
        char shortest[64];
        const auto end = std::to_chars(shortest, shortest + sizeof shortest, value);
        check(end.ec == std::errc() && read_back(shortest, end.ptr, value), 0);

        // A text of more digits than the number needs, which is read by long integers.
        now = "from_chars";
        char precise[128];
        std::snprintf(precise, sizeof precise, "%.40e", static_cast<double>(value));
        check(read_back(precise, precise + std::strlen(precise), value), 40);

        now = "format";
        char expected[800];
        std::snprintf(expected, sizeof expected, "%.*f", precision, static_cast<double>(value));
        check(fixed_text(static_cast<double>(value), precision) == expected, precision);
    }
}

void compare() {
    comparisons = 0;
    differences = 0;
    arrays<signed char>();
    arrays<unsigned char>();
    arrays<short>();
    arrays<unsigned short>();
    arrays<int>();
    arrays<unsigned>();
    arrays<long long>();
    arrays<unsigned long long>();
    arrays<float>();
    arrays<double>();
    strings<char>();
    strings<wchar_t>();
    strings<char32_t>();
    strings<unsigned long long>();
    bitsets<64, char>();
    bitsets<200, wchar_t>();
    expressions<std::regex>("[[=a=]]+");
    expressions<std::wregex>(L"[[=a=]]+");
    numbers<double, unsigned long long>(0x4000000000000000ull);
    numbers<float, unsigned>(0x40000000u);
    runtime_fast_checks(comparisons, differences);
}
}

extern "C" int runtime_differences(void) {
    compare();
    return static_cast<int>(differences);
}

extern "C" int runtime_comparisons(void) { return static_cast<int>(comparisons); }

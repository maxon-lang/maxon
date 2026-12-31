// The part of cxx_runtime_algorithms.cpp that needs other options: std::min, std::max and std::minmax of floating values
// go to the runtime under /fp:fast alone, where no value is a NaN, and std::print asks whether it writes to a console
// where literals are UTF-8, as a chrono value by the locale then goes to wide text and back. A member of cxx_runtime.lib (cxx_runtime.cpp says how it is built):
//   cl /c /O1 /MD /GS /EHsc /std:c++latest /fp:fast /utf-8 /Brepro /experimental:deterministic /pathmap:<folder>=. cxx_runtime_fast.cpp

#include <algorithm>
#include <chrono>
#include <cstdio>
#include <format>
#include <locale>
#include <string>
#include <vector>
#ifdef _MSC_VER
#include <iostream>
#include <print>
#endif

namespace {
volatile bool never;

struct Random {
    unsigned long long state = 0x2545F4914F6CDD1Dull;

    int below(int bound) {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        return static_cast<int>(state % bound);
    }
};

// Equal values of one sign or the other are all that two zeros are here, so values are compared and not their bits.
template <class F> void values(long long &comparisons, long long &differences) {
    Random random;
    for (int round = 0; round < 300; round++) {
        std::vector<F> a(1 + random.below(70));
        for (F &one : a) one = static_cast<F>(random.below(5) - 2) / 2;
        F low = a[0], high = a[0];
        for (F one : a) {
            if (one < low) low = one;
            if (high < one) high = one;
        }
        const auto both = std::ranges::minmax(a);
        const bool holds[] = {std::ranges::min(a) == low, std::ranges::max(a) == high, both.min == low && both.max == high};
        for (bool held : holds) {
            comparisons++;
            if (held) continue;
            if (differences++ < 8) {
                std::printf("difference: min or max of floating values, length %d\n", static_cast<int>(a.size()));
                std::fflush(stdout);
            }
        }
    }
}
}

void runtime_fast_checks(long long &comparisons, long long &differences) {
    values<float>(comparisons, differences);
    values<double>(comparisons, differences);
    comparisons++;
    const std::string day = std::format(std::locale(), "{:L%A}", std::chrono::Monday);
    if (day != "Monday" && differences++ < 8) {
        std::printf("difference: a day of the week by the locale, %s\n", day.c_str());
        std::fflush(stdout);
    }
#ifdef _MSC_VER
    // Never run: what it prints would depend on there being a console.
    if (never) {
        std::println(stdout);
        std::println(std::cout);
        std::print(stdout, "{}", 1);
    }
#endif
}

// What C and C++ that cl compiles with its defaults ask of the runtime that no DLL has, and of the start of a program, one
// function for each: the options of printf and scanf, the handlers of a guarded frame, the iterators over arrays of
// objects, operator new, the algorithms, the text and the threads of the standard library, of which
// cxx_runtime_algorithms.cpp and cxx_runtime_fast.cpp hold the algorithms to plain loops.
// The execution character sets are pinned: under a single-byte one std::format asks the runtime to widen a character that
// it escapes, under a double-byte one for the lead bytes of the set, and under UTF-8 for neither.
// cxx_runtime.lib is built by MSVC 19, in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS /EHsc /std:c++latest /execution-charset:.1252 /Brepro /experimental:deterministic /pathmap:<folder>=. cxx_runtime.cpp
//   cl /c /O1 /MD /GS /EHsc /std:c++latest /execution-charset:.932 /Brepro /experimental:deterministic /pathmap:<folder>=. cxx_runtime_algorithms.cpp
//   cl /c /O1 /MD /GS /EHsc /std:c++latest /fp:fast /utf-8 /Brepro /experimental:deterministic /pathmap:<folder>=. cxx_runtime_fast.cpp
//   cl /c /O2 /MD /GS /Brepro /experimental:deterministic /pathmap:<folder>=. c_runtime.c
//   lib /Brepro /OUT:cxx_runtime.lib cxx_runtime.obj cxx_runtime_algorithms.obj cxx_runtime_fast.obj c_runtime.obj

#include <algorithm>
#include <bitset>
#include <charconv>
#include <chrono>
#include <condition_variable>
#include <cstdio>
#include <format>
#include <mutex>
#include <new>
#include <print>
#include <regex>
#include <shared_mutex>
#include <sstream>
#include <string>
#include <system_error>
#include <thread>
#include <vector>

#include "runtime_formats.h"

namespace {
int destroyed;
int built;
int released;

// Asked by an initializer of C++.
const int early_formats = formats_held();

struct Noted {
    ~Noted() { destroyed++; }
};

__declspec(noinline) void fill(char *buffer, int count) {
    for (int at = 0; at < count; at++) buffer[at] = static_cast<char>('a' + at % 26);
}

// A frame that /GS guards, with an object that a throw through it destroys.
__declspec(noinline) int guarded_throw(int value) {
    char buffer[64];
    Noted noted;
    fill(buffer, sizeof buffer);
    if (value > 0) throw value + buffer[1];
    return buffer[0];
}

// A guarded frame with a __try in a noexcept function.
__declspec(noinline) int guarded_fault(int value) noexcept {
    char buffer[64];
    volatile int zero = 0;
    int result = 0;
    __try {
        fill(buffer, sizeof buffer);
        if (value) result = value / zero;
        else result = buffer[2];
    } __except (1) {
        result = -buffer[2];
    }
    return result;
}

struct Item {
    int value;
    Item() : value(++built) {}
    ~Item() { released += value; }
};

struct Third {
    static inline int made;
    static inline int gone;
    int at;
    Third() : at(++made) {
        if (at == 3) throw at;
    }
    ~Third() { gone = gone * 10 + at; }
};

struct Copied {
    int value;
    Copied() : value(1) {}
    Copied(const Copied &from) : value(from.value + 1) {}
    ~Copied() { released += value; }
};

struct Holder {
    Copied items[3];
};

struct Root {
    int root = 7;
    ~Root() { released++; }
};

struct Leaf : virtual Root {
    Leaf() {}
};

struct Leaves {
    Leaf items[2];
};

struct Shape {
    virtual ~Shape() { released++; }
};
}

extern "C" int runtime_cxx_formats(void) { return formats_held() * 10 + early_formats; }

extern "C" int runtime_guarded(int value) {
    destroyed = 0;
    try {
        int given = guarded_throw(value);
        return given * 10 + destroyed;
    } catch (int thrown) {
        return thrown * 10 + destroyed;
    }
}

extern "C" int runtime_fault(int value) { return guarded_fault(value); }

extern "C" int runtime_arrays(int count) {
    built = released = 0;
    {
        Item *items = new Item[count];
        delete[] items;
    }
    { Item local[3]; }
    return built * 1000 + released;
}

extern "C" int runtime_virtual_destructors(int count) {
    released = 0;
    Shape *shapes = new Shape[count];
    delete[] shapes;
    return released;
}

extern "C" int runtime_third_throws(void) {
    Third::made = Third::gone = 0;
    try {
        Third *all = new Third[5];
        delete[] all;
    } catch (int at) {
        return at * 1000 + Third::gone;
    }
    return 0;
}

extern "C" int runtime_copies(void) {
    released = 0;
    {
        Holder first;
        first.items[2].value = 5;
        Holder second = first;
    }
    return released;
}

extern "C" int runtime_virtual_bases(void) {
    released = 0;
    int sum = 0;
    {
        Leaf leaves[3];
        for (Leaf &leaf : leaves) sum += leaf.root;
    }
    return sum * 100 + released;
}

extern "C" int runtime_virtual_copies(void) {
    released = 0;
    int sum = 0;
    {
        Leaves first;
        first.items[1].root = 9;
        Leaves second = first;
        sum = second.items[0].root * 10 + second.items[1].root;
    }
    return sum * 100 + released;
}

extern "C" int runtime_nothrow(int count) {
    int *some = new (std::nothrow) int[count];
    if (some == nullptr) return -1;
    some[count - 1] = count;
    int given = some[count - 1];
    delete[] some;
    volatile size_t huge = SIZE_MAX / 2;
    char *refused = new (std::nothrow) char[huge];
    return refused == nullptr ? given * 10 + 1 : given * 10;
}

// 2 to the bits of ints: past what a size_t holds, and past what the heap gives.
extern "C" int runtime_too_long(int bits) {
    volatile size_t count = static_cast<size_t>(1) << bits;
    try {
        volatile int *many = new int[count];
        many[0] = 1;
        delete[] many;
        return 0;
    } catch (const std::bad_array_new_length &) {
        return 2;
    } catch (const std::bad_alloc &) {
        return 1;
    }
}

extern "C" int runtime_find(int sought) {
    std::vector<int> numbers;
    for (int at = 0; at < 100; at++) numbers.push_back(at * 3);
    auto found = std::find(numbers.begin(), numbers.end(), sought);
    return found == numbers.end() ? -1 : static_cast<int>(found - numbers.begin());
}

extern "C" int runtime_string_find(void) {
    std::string text = "the quick brown fox jumps over the lazy dog, the end";
    return static_cast<int>(text.find('q') * 10000 + text.find("the", 1) * 100 + text.rfind("the"));
}

extern "C" int runtime_string_sets(void) {
    std::string text = "the quick brown fox jumps over the lazy dog, the end";
    return static_cast<int>(text.find_first_of("xyz") * 10000 + text.find_first_not_of("eht ") * 100 +
                            text.find_last_not_of("dne "));
}

extern "C" int runtime_algorithms(void) {
    std::vector<int> numbers = {5, 1, 9, 1, 7, 9, 3};
    int nines = static_cast<int>(std::count(numbers.begin(), numbers.end(), 9));
    int low = static_cast<int>(std::min_element(numbers.begin(), numbers.end()) - numbers.begin());
    int high = static_cast<int>(std::max_element(numbers.begin(), numbers.end()) - numbers.begin());
    auto both = std::minmax_element(numbers.begin(), numbers.end());
    int ends = static_cast<int>((both.first - numbers.begin()) * 10 + (both.second - numbers.begin()));
    std::reverse(numbers.begin(), numbers.end());
    return nines * 100000 + low * 10000 + high * 1000 + ends * 10 + numbers[0];
}

extern "C" int runtime_moves(void) {
    std::vector<int> numbers = {4, 4, 2, 4, 2, 2, 8};
    numbers.erase(std::unique(numbers.begin(), numbers.end()), numbers.end());
    numbers.erase(std::remove(numbers.begin(), numbers.end(), 2), numbers.end());
    std::replace(numbers.begin(), numbers.end(), 4, 6);
    std::vector<short> all = {1, 2, 3, 4, 5};
    std::vector<short> some = {2, 4};
    std::vector<short> run = {3, 4};
    int has = std::includes(all.begin(), all.end(), some.begin(), some.end()) ? 1 : 0;
    int at = static_cast<int>(std::search(all.begin(), all.end(), run.begin(), run.end()) - all.begin());
    return numbers[0] * 10000 + numbers[1] * 1000 + numbers[2] * 100 + has * 10 + at;
}

extern "C" int runtime_bits(void) {
    std::bitset<16> bits(0xA5);
    std::string text = bits.to_string();
    std::bitset<16> back(text);
    return static_cast<int>(std::count(text.begin(), text.end(), '1') * 1000 + back.to_ulong());
}

// A loop that cl vectorizes, which asks what the processor has.
extern "C" int runtime_vectorized(void) {
    static int rising[1000];
    static int falling[1000];
    for (int at = 0; at < 1000; at++) {
        rising[at] = at;
        falling[at] = 999 - at;
    }
    for (int at = 0; at < 1000; at++) rising[at] = rising[at] > falling[at] ? rising[at] : falling[at];
    int sum = 0;
    for (int at = 0; at < 1000; at++) sum += rising[at];
    return sum;
}

extern "C" int runtime_message(void) { return static_cast<int>(std::system_category().message(2).size()); }

extern "C" int runtime_format(void) {
    std::string shortest = std::format("{} {:.3f} {:g} {}", 1.5, 3.14159, 0.000012345, 0.1f);
    std::string fixed = std::format("{:.30f}|{:.5e}", 1e-20, 12345678.9);
    std::string escaped = std::format("{:?}", "a\tb");
    return (shortest == "1.5 3.142 1.2345e-05 0.1") * 100 + (fixed == "0.000000000000000000010000000000|1.23457e+07") * 10 +
           (escaped == "\"a\\tb\"");
}

extern "C" int runtime_digits(void) {
    char buffer[64];
    char *end = std::to_chars(buffer, buffer + sizeof buffer, 1234.5678, std::chars_format::general, 6).ptr;
    double back = 0;
    std::from_chars(buffer, end, back);
    char *shortest = std::to_chars(buffer, buffer + sizeof buffer, 123456.0f).ptr;
    double huge = 0;
    const char *text = "1.25e300";
    std::from_chars(text, text + 8, huge);
    return (back == 1234.57) * 100 + static_cast<int>(shortest - buffer) * 10 + (huge == 1.25e300);
}

extern "C" int runtime_stream(void) {
    std::ostringstream out;
    out << 42 << " " << 2.5;
    return out.str() == "42 2.5";
}

extern "C" int runtime_locks(void) {
    std::shared_mutex shared;
    int value = 0;
    std::once_flag once;
    for (int at = 0; at < 2; at++) std::call_once(once, [&] { value += 1000; });
    {
        std::unique_lock held(shared);
        value += 1;
    }
    {
        std::shared_lock held(shared);
        value += 10;
    }
    if (shared.try_lock()) shared.unlock();
    if (shared.try_lock_shared()) shared.unlock_shared();
    std::this_thread::sleep_for(std::chrono::milliseconds(5));
    std::mutex alone;
    std::condition_variable never;
    std::unique_lock held(alone);
    // A wait may end before its time for no reason.
    for (int attempt = 0; attempt < 100; attempt++) {
        if (never.wait_for(held, std::chrono::milliseconds(5)) != std::cv_status::timeout) continue;
        value += 100;
        break;
    }
    return value;
}

extern "C" int runtime_regex(void) {
    std::regex pattern("[[=a=]]+b");
    return std::regex_match("aaab", pattern) ? 1 : 0;
}

extern "C" int runtime_print(int value) {
    std::vprint_unicode(stdout, "std::print wrote {}\n", std::make_format_args(value));
    std::fflush(stdout);
    return value;
}

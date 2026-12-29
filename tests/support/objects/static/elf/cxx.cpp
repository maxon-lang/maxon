// C++ with its runtime: an exception thrown from a deep frame and caught above it, which runs the destructors between,
// standard strings, and the destructor of a static object. Needs libstdc++, which brings libgcc_s.
#include <cstdio>
#include <stdexcept>
#include <string>
#include "by.h"

namespace {
int released;

struct Held {
    ~Held() { released++; }
};

struct Said {
    const char *text;
    ~Said() { std::puts(text); }
} said{TEXT(BY) ": destructor of a static object of C++"};

__attribute__((noinline)) int fall(int depth) {
    Held held;
    if (depth == 0) throw std::out_of_range("thrown from the deepest frame");
    return fall(depth - 1) + 1;
}
}

// The length of what the exception says times a hundred, and how many destructors it ran.
extern "C" int N(cxx_caught)(int depth) {
    released = 0;
    try {
        return fall(depth);
    } catch (const std::exception &caught) {
        return static_cast<int>(std::string(caught.what()).size()) * 100 + released;
    }
}

// Words, each said twice, with a comma between each two.
extern "C" const char *N(cxx_twice)(const char *words) {
    static std::string kept;
    std::string all(words);
    kept.clear();
    for (std::string::size_type from = 0; from < all.size();) {
        std::string::size_type to = all.find(' ', from);
        if (to == std::string::npos) to = all.size();
        std::string word = all.substr(from, to - from);
        if (!kept.empty()) kept += ", ";
        kept += word + word;
        from = to + 1;
    }
    return kept.c_str();
}

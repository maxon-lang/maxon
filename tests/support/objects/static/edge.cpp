// Exceptions at the edge of a library of C++: ones that leave it, and ones caught inside it around a callback. One source for
// every system: the command.txt of elf and of macho builds the archives, and edge.lib is built by MSVC 19, in this folder,
// whose full path stands as <folder>:
//   cl /c /O2 /MD /GS /EHsc /std:c++20 /Brepro /experimental:deterministic /pathmap:<folder>=. edge.cpp
//   lib /Brepro /OUT:edge.lib edge.obj

#include <cstdio>
#include <stdexcept>
#include <thread>

#ifndef BY
#define BY
#endif
#include "elf/by.h"

namespace {
// Says so where its frame is unwound, which a search that finds no handler never does.
struct Frame {
    ~Frame() {
        std::puts("a frame of the library was unwound");
        std::fflush(stdout);
    }
};

[[noreturn]] void fall() { throw std::runtime_error("thrown out of the library"); }

struct Carried {
    int value;
};

struct Held {
    int &released;
    ~Held() { released++; }
};

[[noreturn]] void beneath(int (*of)(int), int x, int &released) {
    Held held{released};
    throw Carried{of(x)};
}
}

// Throws what nothing here catches.
extern "C" int N(edge_throws)(int x) {
    (void)x;
    Frame frame;
    fall();
}

// Starts a thread of C++ that throws what nothing catches.
extern "C" int N(edge_thread_throws)(void) {
    std::thread thread([] {
        Frame frame;
        fall();
    });
    thread.join();
    return 0;
}

// What the call gave times 10, and the destructors that ran on the way of an exception thrown here after it.
extern "C" int N(edge_catches)(int (*of)(int), int x) {
    int released = 0;
    try {
        beneath(of, x, released);
    } catch (const Carried &carried) {
        return carried.value * 10 + released;
    }
}

// What the call gave, or -1 where an exception came out of it, as one does from a call of edge_throws that no frame between
// stops.
extern "C" int N(edge_guards)(int (*of)(int), int x) {
    try {
        return of(x);
    } catch (...) {
        return -1;
    }
}

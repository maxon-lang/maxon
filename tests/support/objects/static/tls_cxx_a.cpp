// C++ whose thread-local objects, static objects, types and exceptions cross two members, the first of which this is. One set
// of sources for every system: the command.txt of elf and of macho builds the archives, and tls_cxx.lib is built by MSVC 19,
// in this folder, whose full path stands as <folder>:
//   cl /c /O2 /MD /GS /EHsc /std:c++20 /Brepro /experimental:deterministic /pathmap:<folder>=. tls_cxx_a.cpp tls_cxx_b.cpp tls_once.cpp
//   lib /Brepro /OUT:tls_cxx.lib tls_cxx_a.obj tls_cxx_b.obj tls_once.obj

#include <cstdio>
#include <typeinfo>
#include "tls_cxx.h"

using namespace N(tls_cxx);

namespace {
std::atomic<int> built;
std::atomic<int> destroyed;

struct Kept {
    int value = 5;
    Kept() { built++; }
    // The line is all that can be seen of the destructors that run as the process ends.
    ~Kept() {
        destroyed++;
        std::puts("a thread_local of C++" TEXT(BY) " is destroyed");
        std::fflush(stdout);
    }
};
thread_local Kept kept;

// Volatile, so that the constructors cannot be run by the compiler.
volatile int order;

struct Step {
    explicit Step(int digit) { order = order * 10 + digit; }
};
Step first(1);
Step second(2);
Step third(3);

std::atomic<int> constructed;

struct Slow {
    int value = 1;
    Slow() {
        constructed++;
        std::this_thread::yield();
    }
};

int slow_value() {
    static Slow slow;
    return slow.value;
}

volatile int local_start = 10;
}

// The calling thread's object, which the first call of a thread constructs.
extern "C" int N(tls_cxx_kept)(int by) { return kept.value += by; }

extern "C" int N(tls_cxx_built)(void) { return built; }

extern "C" int N(tls_cxx_destroyed)(void) { return destroyed; }

// Threads that each write their own object: the wrong readings times 10000, the constructors run times 100, and the destructors.
extern "C" int N(tls_cxx_threads)(void) {
    int built_before = built, destroyed_before = destroyed;
    std::atomic<int> wrong{0};
    Meeting written;
    on_threads([&](int at) {
        kept.value += at;
        written.arrive();
        wrong += kept.value != 5 + at;
    });
    return wrong * 10000 + (built - built_before) * 100 + (destroyed - destroyed_before);
}

extern "C" int N(tls_cxx_local)(void) {
    thread_local int calls = local_start;
    return ++calls;
}

// What this member sees of the thread's count after both members added to it.
extern "C" int N(tls_cxx_shared)(void) {
    reached++;
    reach_again();
    return reached;
}

// The tickets that this member and the other took.
extern "C" int N(tls_cxx_tickets)(void) {
    int mine = next_ticket();
    return mine * 10 + other_ticket();
}

// The sums after this member and then the other added.
extern "C" int N(tls_cxx_total)(int by) {
    int mine = total(by);
    return mine * 100 + other_total(by);
}

extern "C" int N(tls_cxx_order)(void) { return order; }

// The constructions of the static times 100, and what the threads that reached it at once read.
extern "C" int N(tls_cxx_static)(void) {
    std::atomic<int> read{0};
    Meeting started;
    on_threads([&](int) {
        started.arrive();
        read += slow_value();
    });
    return constructed * 100 + read;
}

// Of a shape that the other member makes: its sides, which class a dynamic_cast finds, whether typeid says a triangle, and the
// destructors that deleting it ran.
extern "C" int N(tls_cxx_shapes)(int sides) {
    Shape *shape = make_shape(sides);
    int kind = dynamic_cast<Triangle *>(shape) ? 1 : dynamic_cast<Square *>(shape) ? 2 : 0;
    int is_triangle = typeid(*shape) == typeid(Triangle);
    int edges = shape->sides();
    int before = shapes_destroyed;
    delete shape;
    return edges * 1000 + kind * 100 + is_triangle * 10 + (shapes_destroyed - before);
}

// What the other member's exception carries times 100, and the destructors that ran on its way.
extern "C" int N(tls_cxx_caught)(int depth) {
    int released = 0;
    try {
        return fall(depth, released);
    } catch (const Fallen &fallen) {
        return fallen.from * 100 + released;
    }
}

// What the members of the C++ archive share.
#pragma once

#include <atomic>
#include <thread>
#include <vector>

#ifndef BY
#define BY
#endif
#include "elf/by.h"

// Named for the compiler, so that one compiler's members share nothing with the other's in an archive that holds both.
namespace N(tls_cxx) {

constexpr int Threads = 8;

inline thread_local int reached = 0;

inline int next_ticket() {
    static thread_local int ticket = 0;
    return ++ticket;
}

template <class T> T total(T by) {
    static thread_local T sum = 0;
    return sum += by;
}

struct Shape {
    virtual ~Shape();
    virtual int sides() const = 0;
};

struct Triangle : Shape {
    int sides() const override;
};

struct Square : Shape {
    int sides() const override;
};

struct Fallen {
    int from;
};

struct Held {
    int &released;
    ~Held() { released++; }
};

// Each arrival returns when every one of the threads has arrived.
class Meeting {
    std::atomic<int> arrived{0};

public:
    void arrive() {
        arrived++;
        while (arrived.load() < Threads) std::this_thread::yield();
    }
};

// Runs body on each of the threads, with its index, and waits for them all.
template <class Body> void on_threads(Body body) {
    std::vector<std::thread> threads;
    for (int at = 0; at < Threads; at++) threads.emplace_back(body, at);
    for (std::thread &thread : threads) thread.join();
}

// Of tls_cxx_b.cpp.
extern std::atomic<int> shapes_destroyed;
Shape *make_shape(int sides);
int fall(int depth, int &released);
void reach_again();
int other_ticket();
int other_total(int by);

}

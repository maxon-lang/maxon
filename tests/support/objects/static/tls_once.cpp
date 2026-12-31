// std::call_once, in a member of the C++ archive of its own, built as tls_cxx_a.cpp says: libstdc++ reaches its function by
// thread-local variables of its own, which not every link takes.
#include <mutex>
#include "tls_cxx.h"

using namespace N(tls_cxx);

namespace {
std::once_flag flag;
std::atomic<int> calls;
}

// The calls that were made times 100, and how many threads saw one made.
extern "C" int N(tls_once)(void) {
    std::atomic<int> seen{0};
    Meeting started;
    on_threads([&](int) {
        started.arrive();
        std::call_once(flag, [] { calls++; });
        seen += calls == 1;
    });
    return calls * 100 + seen;
}

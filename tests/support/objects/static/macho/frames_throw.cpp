// A throw that is caught in the library, past a frame with something to destroy. THROWN names the copy: one is built with a
// frame pointer and compact rows, one without and with entries of __eh_frame.
#define PASTE_AGAIN(a, b) a##b
#define PASTE(a, b) PASTE_AGAIN(a, b)
#define N(name) PASTE(name, THROWN)

namespace {
struct Thrown {
    int value;
};

int destroyed;

struct Held {
    ~Held() { destroyed++; }
};

__attribute__((noinline)) void raise_past(int value) {
    Held held;
    if (value > 0) throw Thrown{value};
}
}

// The value that was thrown times ten and how often something was destroyed on the way.
extern "C" int N(frames_caught)(int value) {
    destroyed = 0;
    try {
        Held outer;
        raise_past(value);
    } catch (const Thrown &thrown) {
        return thrown.value * 10 + destroyed;
    }
    return destroyed;
}

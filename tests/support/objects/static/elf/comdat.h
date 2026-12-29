// What two members of one compiler both define, each in a COMDAT group. A namespace for each compiler keeps their copies apart.
#include <stddef.h>
#include "by.h"

namespace N(shapes) {

template <class T> __attribute__((noinline)) T twice(T value) { return value + value; }

// One counter, however many members have the function.
inline __attribute__((noinline)) int next_ticket() {
    static int ticket = 100;
    return ++ticket;
}

struct Shape {
    virtual int sides() const { return 0; }
    virtual int area(int side) const { return side * side; }
};

struct Triangle : Shape {
    int sides() const override { return 3; }
    int area(int side) const override { return side * side / 2; }
};

struct Box {
    int side;
    explicit Box(int s) : side(s) {}
    virtual ~Box() { side = 0; }
    virtual int volume() const { return side * side * side; }
};

}

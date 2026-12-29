// What both C++ members define and one of each must stand: a template's copies, inline variables, the variable of an inline
// function and its guard, and the table of virtual functions of a class.
#pragma once

inline int next_start() {
    static volatile int start = 100;
    return start;
}

inline int inline_count = 5;
inline int inline_counted = next_start() + 1;

inline int next_ticket() {
    static int ticket = next_start();
    return ++ticket;
}

template <class T> T twice(T value) { return value + value; }

template <class T> struct Holder {
    static T held;
};
template <class T> T Holder<T>::held = T(3);

struct Shape {
    virtual int sides() const { return 0; }
    virtual int area(int edge) const { return edge * edge; }
};

struct Triangle : Shape {
    int sides() const override { return 3; }
    int area(int edge) const override { return edge * edge / 2; }
};

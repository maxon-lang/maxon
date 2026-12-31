// The second member of the C++ archive, built as tls_cxx_a.cpp says: what the first reaches across the edge between them.
#include "tls_cxx.h"

namespace N(tls_cxx) {

std::atomic<int> shapes_destroyed;

Shape::~Shape() { shapes_destroyed++; }
int Triangle::sides() const { return 3; }
int Square::sides() const { return 4; }

Shape *make_shape(int sides) { return sides == 3 ? static_cast<Shape *>(new Triangle) : new Square; }

int fall(int depth, int &released) {
    Held held{released};
    if (depth == 0) throw Fallen{7};
    return fall(depth - 1, released) + 1;
}

void reach_again() { reached += 10; }

int other_ticket() { return next_ticket(); }

int other_total(int by) { return total(by); }

}

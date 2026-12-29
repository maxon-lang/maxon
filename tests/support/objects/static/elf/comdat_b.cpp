#include <stdlib.h>
#include "comdat.h"

using namespace N(shapes);

extern "C" int N(comdat_ticket_b)(void) { return next_ticket(); }

extern "C" int N(comdat_box)(int side) {
    Box *volatile box = new Box(side);
    int volume = box->volume() + twice(side);
    delete box;
    return volume;
}

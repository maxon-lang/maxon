#include "bounded.h"

typedef struct {
    const void *bytes;
    size count;
} piece;

extern long writev(int file, const piece *pieces, int count);
extern _Noreturn void abort(void);

#define STANDARD_ERROR 2
#define PIECE_COUNT 2

static _Noreturn void end_program(const char *function, const char *reason)
{
    piece line[PIECE_COUNT] = {{function, strlen(function)}, {reason, strlen(reason)}};

    /* The program ends whether or not anyone can be told. */
    (void)writev(STANDARD_ERROR, line, PIECE_COUNT);
    abort();
}

_Noreturn void __maxon_past_end(const char *function)
{
    end_program(function, " would go past the end of its buffer\n");
}

_Noreturn void __maxon_without_mode(const char *function)
{
    end_program(function, " may create a file and has no mode for it\n");
}

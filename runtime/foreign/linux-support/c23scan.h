/* scanf and its like as C23 has them: the older function, but that %i reads a number in base 2 after 0b or 0B, and %b
 * is a number in base 2. A format that has neither goes to the older function whole. Another goes to it one step at a
 * time, each step ending in a %n that says how far it came, and a %i or a %b is read here.
 *
 * The file that includes this one says what a character is, `character`, and `or_end` for one or the end of the input,
 * and names the functions of its kind. */

#include "c23number.h"

/* What a step did: read what it asks for, met something else, or met the end of the input before it could. */
typedef enum { step_read, step_failed, step_ended } step;

/* The input, a stream or a text that ends in 0, and how many characters were taken of it. */
typedef struct {
    stream *from;
    const character *text;
    long taken;
} input;

/* A conversion of a format, from its percent sign. */
typedef struct {
    int skips;
    int position;
    /* 0 where the format gives none. */
    size width;
    int allocates;
    /* The bytes of an integer that it stores. */
    int bytes;
    character kind;
    /* What follows the percent sign and a position, and what follows the conversion. */
    const character *body;
    const character *after;
} conversion;

static int is_digit(or_end c)
{
    return c >= '0' && c <= '9';
}

static size read_count(const character **at)
{
    size count = 0;

    for (; is_digit((or_end)**at); *at += 1) {
        if (count < LONG_LIMIT / 10 - 1) count = count * 10 + (size)(**at - '0');
    }
    return count;
}

/* The bytes of the integer that a length asks for, and the format after the length. */
static int read_length(const character **at)
{
    character first = **at;

    switch (first) {
    case 'h':
    case 'l':
        *at += 1;
        if (**at != first) return first == 'h' ? sizeof(short) : sizeof(long);
        *at += 1;
        return first == 'h' ? sizeof(char) : sizeof(long long);
    case 'j':
    case 'z':
    case 't':
    case 'q':
    case 'L':
        *at += 1;
        return sizeof(long);
    default:
        return sizeof(int);
    }
}

static conversion read_conversion(const character *percent)
{
    conversion one = {0};
    const character *at = percent + 1;
    const character *digits = at;
    size count = read_count(&at);

    if (at != digits && *at == '$') {
        at += 1;
        one.position = (int)count;
    } else {
        at = digits;
    }
    one.body = at;

    /* The flags ' and I are glibc's. */
    for (; *at == '*' || *at == '\'' || *at == 'I'; at++) one.skips |= *at == '*';
    one.width = read_count(&at);
    if (*at == 'm') {
        one.allocates = 1;
        at += 1;
    }
    one.bytes = read_length(&at);
    one.kind = *at;
    if (*at != 0) at += 1;

    if (one.kind == '[') {
        if (*at == '^') at += 1;
        if (*at == ']') at += 1;
        while (*at != 0 && *at != ']') at += 1;
        if (*at != 0) at += 1;
    }
    one.after = at;
    return one;
}

static int is_whole_number(const conversion *one)
{
    return (one->kind == 'i' || one->kind == 'b') && !one->allocates;
}

static int asks_for_binary(const character *format)
{
    while (*format != 0) {
        if (*format == '%') {
            conversion one = read_conversion(format);

            if (is_whole_number(&one)) return 1;
            format = one.after;
        } else {
            format += 1;
        }
    }
    return 0;
}

static or_end take(input *of)
{
    or_end next = of->from != 0 ? TAKE_FROM(of->from) : *of->text != 0 ? (or_end)(TEXT_CHARACTER)*of->text++ : END;

    if (next != END) of->taken += 1;
    return next;
}

static void give_back(input *of, or_end last)
{
    if (last == END) return;
    of->taken -= 1;
    if (of->from != 0)
        GIVE_BACK_TO(last, of->from);
    else
        of->text -= 1;
}

/* One step of a format by the older function: the text from `from` to `end`, after a percent sign for a conversion. What it
 * reads goes in `place`, null for a step that stores nothing. `room` holds the format and what is added to it. */
static step delegate(input *of, int converts, const character *from, const character *end, void *place, character *room)
{
    character *at = room;
    int taken = -1;
    int answer;

    if (converts) *at++ = '%';
    while (from != end) *at++ = *from++;
    *at++ = '%';
    *at++ = 'n';
    *at = 0;

    if (place != 0)
        answer = of->from != 0 ? SCAN_STREAM(of->from, room, place, &taken) : SCAN_TEXT(of->text, room, place, &taken);
    else
        answer = of->from != 0 ? SCAN_STREAM(of->from, room, &taken) : SCAN_TEXT(of->text, room, &taken);

    /* Only a step that was read whole comes to its %n. */
    if (taken < 0) return answer == END_OF_FILE ? step_ended : step_failed;
    of->taken += taken;
    if (of->from == 0) of->text += taken;
    return step_read;
}

static or_end take_within(input *of, size *width)
{
    if (*width == 0) return END;
    *width -= 1;
    return take(of);
}

#define NO_DIGIT 99

static unsigned long digit_of(or_end c)
{
    if (is_digit(c)) return (unsigned long)(c - '0');
    if (c >= 'a' && c <= 'f') return (unsigned long)(c - 'a') + 10;
    if (c >= 'A' && c <= 'F') return (unsigned long)(c - 'A') + 10;
    return NO_DIGIT;
}

/* The number of a %i or a %b. One that ends in its prefix is none, and no more than one character can be given back. */
static step read_number(input *of, const conversion *one, number *read)
{
    size width = one->width != 0 ? one->width : UNSIGNED_LIMIT;
    unsigned long base = one->kind == 'b' ? 2 : 10;
    int has_digits = 0;
    or_end next = take(of);

    while (IS_SPACE(next)) next = take(of);
    if (next == END) return step_ended;

    width -= 1;
    read->negative = next == '-';
    if (next == '-' || next == '+') next = take_within(of, &width);

    if (next == '0') {
        next = take_within(of, &width);
        if (next == 'b' || next == 'B') {
            base = 2;
            next = take_within(of, &width);
        } else if (one->kind == 'i' && (next == 'x' || next == 'X')) {
            base = 16;
            next = take_within(of, &width);
        } else {
            if (one->kind == 'i') base = 8;
            has_digits = 1;
        }
    }

    for (; digit_of(next) < base; next = take_within(of, &width)) {
        add_digit(read, digit_of(next), base);
        has_digits = 1;
    }
    give_back(of, next);
    return has_digits ? step_read : step_failed;
}

static void store(void *place, int bytes, unsigned long value)
{
    switch (bytes) {
    case sizeof(char):
        *(unsigned char *)place = (unsigned char)value;
        break;
    case sizeof(short):
        *(unsigned short *)place = (unsigned short)value;
        break;
    case sizeof(int):
        *(unsigned *)place = (unsigned)value;
        break;
    case sizeof(long):
        *(unsigned long *)place = value;
        break;
    default:
        __builtin_unreachable();
    }
}

/* Every argument of a scanf is a pointer. */
static void *place_at(va_list places, int position)
{
    va_list left;
    void *place = 0;

    va_copy(left, places);
    for (int at = 0; at < position; at++) place = va_arg(left, void *);
    va_end(left);
    return place;
}

static int scan_by_steps(input *of, const character *format, va_list places, character *room)
{
    step last = step_read;
    int position = 0;
    int stored = 0;

    while (*format != 0 && last == step_read) {
        const character *from = format;
        void *place = 0;
        conversion one;

        if (*format != '%') {
            while (*format != 0 && *format != '%') format += 1;
            last = delegate(of, 0, from, format, 0, room);
            continue;
        }

        one = read_conversion(format);
        format = one.after;
        if (one.kind == 0) return stored;
        if (one.kind != '%' && !one.skips) place = place_at(places, one.position != 0 ? one.position : ++position);

        if (one.kind == 'n') {
            if (place != 0) store(place, one.bytes, (unsigned long)of->taken);
            continue;
        }

        if (is_whole_number(&one)) {
            number read = {0, 0, 0};

            last = read_number(of, &one, &read);
            if (last == step_read && place != 0)
                store(place, one.bytes, one.kind == 'i' ? (unsigned long)signed_of(read) : unsigned_of(read));
        } else {
            last = delegate(of, 1, one.body, one.after, place, room);
        }
        if (last == step_read && place != 0) stored += 1;
    }
    return last == step_ended && stored == 0 ? END_OF_FILE : stored;
}

static int scan(input of, const character *format, va_list places)
{
    character *room;
    int stored;

    if (!asks_for_binary(format))
        return of.from != 0 ? SCAN_STREAM_LIST(of.from, format, places) : SCAN_TEXT_LIST(of.text, format, places);

    room = malloc((LENGTH(format) + sizeof "%%n") * sizeof(character));
    if (room == 0) return END_OF_FILE;
    if (of.from != 0) flockfile(of.from);
    stored = scan_by_steps(&of, format, places, room);
    if (of.from != 0) funlockfile(of.from);
    free(room);
    return stored;
}

/* __isoc23_<listed> takes its places as a list and __isoc23_<variadic> as arguments; the parameters before the format
 * come last. */
#define SCANS(listed, variadic, stream_read, text_read, ...)                                                          \
    SUPPLIED int __isoc23_##listed(__VA_ARGS__ __VA_OPT__(, ) const character *format, va_list places)                \
    {                                                                                                                 \
        return scan((input){stream_read, text_read, 0}, format, places);                                              \
    }                                                                                                                 \
                                                                                                                      \
    SUPPLIED int __isoc23_##variadic(__VA_ARGS__ __VA_OPT__(, ) const character *format, ...)                         \
    {                                                                                                                 \
        va_list places;                                                                                               \
        int stored;                                                                                                   \
                                                                                                                      \
        va_start(places, format);                                                                                     \
        stored = scan((input){stream_read, text_read, 0}, format, places);                                            \
        va_end(places);                                                                                               \
        return stored;                                                                                                \
    }

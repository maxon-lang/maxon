typedef unsigned long uLong;
enum color { RED, GREEN = 5, BLUE };
typedef enum { OFF, ON } state;
typedef enum mode { FAST = -1, SLOW } mode_name;
enum { LIMIT = 100, HUGE_LIMIT = 0xFFFFFFFF };

#define ANSWER 42
#define MASK 0xffu
#define SMALLEST (-0x10)
#define BIG 1L
#define BIGGER 4294967296LL
#define SIZE sizeof(int)
#define LETTER 'A'
#define OWN ((uLong)7)
#define OWN_ENUM ((state)1)
#define RATIO 1.5
#define THIRD 0.25f
#define NAME "a\tb{c}\"\\"
#define LAST ((void *)-1)
#define SQUARE(x) ((x) * (x))
#define WIDE L"x"
#define GUARD
#define RED RED

enum color next(enum color c, state s);
enum mode current(void);

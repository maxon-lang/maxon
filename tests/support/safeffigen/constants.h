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

typedef void *handle;
typedef struct window__ *window;
typedef long long long_ptr;
typedef unsigned long long ulong_ptr;
typedef unsigned long dword;
typedef long long32;
typedef void (*destructor)(void *);
extern int anchor;

#define INVALID ((handle)(long_ptr)-1)
#define MASKED ((handle)(dword)-1)
#define CURRENT_USER ((handle)(ulong_ptr)((long32)0x80000001))
#define SIGNED ((void *)-1L)
#define UNSIGNED ((void *)-1U)
#define TRANSIENT ((destructor)-1)
#define IGNORE ((void (*)(int))1)
#define NOTHING ((void *)0)
#define LAST_HANDLE ((window)0xffff)
#define PAST_HANDLES ((window)0x10000)
#define LOWEST ((handle)-2147483648LL)
#define BELOW_LOWEST ((handle)-2147483649LL)
#define HERE ((void *)&anchor)
#define SQUARE(x) ((x) * (x))
#define WIDE L"x"
#define GUARD
#define RED RED

enum color next(enum color c, state s);
enum mode current(void);

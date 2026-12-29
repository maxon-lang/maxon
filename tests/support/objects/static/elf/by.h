// Every source is built by each compiler into one archive, so each name takes the compiler's suffix.
#define PASTE_AGAIN(a, b) a##b
#define PASTE(a, b) PASTE_AGAIN(a, b)
#define N(name) PASTE(name, BY)
#define TEXT_AGAIN(a) #a
#define TEXT(a) TEXT_AGAIN(a)

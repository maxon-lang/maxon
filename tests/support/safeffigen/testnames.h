typedef double ratio;
enum colour { RED, GREEN };

#define decideLeft 1

int decideX(int x);
int take(int lib, int result);
int both(int x, int X);
void done(int done);
int side(int left);
_Bool flag(void);
const char *version(void);
ratio half(ratio value);
enum colour pick(void);
void *raw(void);
struct layout { int at; };
struct offsets { char at; int then; };
int place(const struct layout *a, const struct offsets *b);

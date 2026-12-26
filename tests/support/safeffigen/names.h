typedef struct type { int type; int type_; int clone; int __pad; int from; } type;
struct type_ { int type_; int type; };
struct String { int x; };
typedef struct __impl __impl;
typedef unsigned int Self;

#define end_ 2
#define __VERSION_OF_LIB 3
#define function_ 5
#define function 4

void values(type a, struct type_ b, struct String c, Self d);
void keywords(int type, int type_, int self, int self_, int match);
void unnamed(int, int, __impl *);
void underscores(int __fd, int fd, int _, int __);
void mutates(int mutates, int sets, int consumes, int let);
int end(int end);
int open(int a);
int lastError(void);
int __hidden(void);
int with$dollar(void);

struct creates { int create; int create_; };
struct reversed { int create_; int create; };
struct alone { int create; };
struct reserved { int __create; };
void factories(struct creates a, struct reversed b, struct alone c, struct reserved d);

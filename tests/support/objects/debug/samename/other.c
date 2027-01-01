// A unit with a record of the name at the same line of another header of the same name, and one that writes `nested` whole.
#include "x/types.h"
#include "nested.h"
static struct node head;
int list(void) { return head.k; }
int first(struct nested *r) { return r->head; }

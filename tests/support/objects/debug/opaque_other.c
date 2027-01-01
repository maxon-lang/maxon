// A record of the same tag as opaque_user.c's, which is another record.

struct node { void *next; int k; char pad; };
static struct node head;

int use_list(void) { return head.k; }

// A unit that passes a record which it only declares: another unit without debug information defines it, and a third has a
// record of its own by the same tag. build.sh records the commands.

struct node;
extern int node_x(struct node *);

int use_node(struct node *r) { return node_x(r); }

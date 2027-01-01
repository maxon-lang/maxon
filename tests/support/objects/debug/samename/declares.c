// A unit that only declares the records that it passes. build.sh records the commands.
struct node;
struct nested;
int node_x(struct node *r);
int use_v(struct node *r) { return node_x(r); }
int use_nested(struct nested *r) { return r != 0; }

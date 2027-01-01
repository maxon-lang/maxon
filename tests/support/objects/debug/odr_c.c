/* A unit of C, whose records are no unit of C++'s. */
struct only_c { int a; };
struct pt { char q; };
int c_only(struct only_c *p) { return p->a; }
int c_pt(struct pt *p) { return p->q; }

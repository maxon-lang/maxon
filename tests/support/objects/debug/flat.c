// A struct with an unnamed member, whose fields CodeView writes in the record that holds it. build.sh records the command.

struct flat { int kind; struct { char low; long long high; }; char tail; };

__declspec(dllexport) int use_flat(struct flat *r) { return r->kind + r->low; }

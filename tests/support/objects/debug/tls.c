// A thread-local variable: the debug information of an object says its place in a thread's block by a relocation of its own.
// build.sh records every command.

struct tls_record { char tag; int count; };
__thread struct tls_record record;

int use_tls(struct tls_record *r) { return r->count + record.count; }

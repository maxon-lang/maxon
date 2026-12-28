// The member of tls.lib, which has thread-local storage and is refused. MSVC 19.52.37032, in this folder, whose full path
// stands as <folder>:
//   cl /c /O2 /MD /GS /Brepro /experimental:deterministic /pathmap:<folder>=. tls.c
//   lib /Brepro /OUT:tls.lib tls.obj

__declspec(thread) int per_thread = 5;

int tls_read(int x) { return per_thread + x; }

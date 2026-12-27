/* A library whose file of declarations is written for one target and then listed for another. */

typedef unsigned long row_id;
enum mode { MODE_A, MODE_B };

int lib_run(row_id row, enum mode m);
#ifdef _WIN32
int lib_windows_call(int a);
#else
int posix_call(int a);
#endif
int win_reset(int a);
int lib_other(long a);

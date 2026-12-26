#include <windows.h>
#include <stdio.h>
#include <intrin.h>
static LONG CALLBACK seen(EXCEPTION_POINTERS *e) {
  char here; printf("dispatch bytes: %lld (rsp at the fault less the handler's frame)\n", (long long)(e->ContextRecord->Rsp - (DWORD64)&here));
  printf("context flags: %08lx\n", e->ContextRecord->ContextFlags); fflush(stdout); ExitProcess(0);
}
int main(void) {
  int r[4]; char name[49] = {0}; for (int i = 0; i < 3; i++) { __cpuid(r, 0x80000002 + i); memcpy(name + 16 * i, r, 16); }
  DWORD64 on = GetEnabledXStateFeatures(); DWORD n = 0;
  printf("processor: %s\nxcr0: %llx, enabled for the process: %llx\n", name, _xgetbv(0), on);
  __cpuidex(r, 7, 0); printf("avx512f %d, amx-tile %d\n", (r[1] >> 16) & 1, (r[3] >> 24) & 1);
  __cpuidex(r, 13, 0); printf("xsave size enabled %d, most %d\n", r[1], r[2]);
  InitializeContext(NULL, CONTEXT_ALL | CONTEXT_XSTATE, NULL, &n); printf("InitializeContext bytes: %lu\n", n); fflush(stdout);
  AddVectoredExceptionHandler(1, seen); *(volatile int *)0 = 1; return 1;
}

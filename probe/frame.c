// Prints how far below the stack pointer of a fault Windows writes, and the parts of its frame that it says itself.
#include <windows.h>
#include <stdio.h>
#include <string.h>
#include <intrin.h>
#define ROOM 65536
// mingw's headers have no CONTEXT_EX.
typedef struct { LONG Offset; DWORD Length; } PART;
typedef struct { PART All, Legacy, XState; } PARTS;
static volatile unsigned char *low, *at;
static LONG CALLBACK seen(EXCEPTION_POINTERS *e) {
  volatile unsigned char *p = low;
  while (*p == 0xA5) p++;
  char here;
  CONTEXT *c = e->ContextRecord; PARTS *x = (PARTS *)(c + 1); DWORD64 sp = c->Rsp, mask = 0; DWORD len = 0;
  GetXStateFeaturesMask(c, &mask);
  printf("written below the fault: %lld (sp mod 64 %d)\n", (long long)(sp - (DWORD64)p), (int)(sp % 64));
  printf("to the handler: %lld, to the context: %lld, to the record: %lld\n", (long long)(sp - (DWORD64)&here), (long long)(sp - (DWORD64)c), (long long)(sp - (DWORD64)e->ExceptionRecord));
  if ((c->ContextFlags & CONTEXT_XSTATE) == CONTEXT_XSTATE)
    printf("context flags %08lx, all %lu, xstate at %ld of %lu bytes, features in it %llx\n", c->ContextFlags, x->All.Length, x->XState.Offset, x->XState.Length, mask);
  for (int i = 2; i < 20; i++) { void *f = LocateXStateFeature(c, i, &len); if (f) printf("feature %d: %lu bytes\n", i, len); }
  fflush(stdout); ExitProcess(0); return 0;
}
static __attribute__((noinline)) void faults(void) {
  unsigned char room[ROOM + 4096];
  for (int i = 0; i < ROOM + 4096; i++) ((volatile unsigned char *)room)[i] = 0xA5;
  low = room;
}
static __attribute__((noinline)) void reads(void) { *(volatile int *)0 = 1; }
int main(void) {
  int r[4]; char name[49] = {0}; for (int i = 0; i < 3; i++) { __cpuid(r, 0x80000002 + i); memcpy(name + 16 * i, r, 16); }
  DWORD64 on = GetEnabledXStateFeatures(); DWORD n = 0, m = 0;
  __cpuid(r, 1);
  printf("processor: %s, signature %x\nxcr0: %llx, enabled for the process: %llx\n", name, r[0], _xgetbv(0), on);
  __cpuidex(r, 7, 0); printf("avx512f %d, amx-tile %d\n", (r[1] >> 16) & 1, (r[3] >> 24) & 1);
  __cpuidex(r, 13, 0); printf("xsave size enabled %d, most %d\n", r[1], r[2]);
  __cpuidex(r, 13, 1); printf("xsaves features %x, size %d\n", r[0], r[1]);
  InitializeContext(NULL, CONTEXT_ALL | CONTEXT_XSTATE, NULL, &n);
  typedef BOOL(WINAPI * two)(PVOID, DWORD, PCONTEXT *, PDWORD, ULONG64);
  two init = (two)GetProcAddress(GetModuleHandleA("kernel32.dll"), "InitializeContext2");
  if (init) init(NULL, CONTEXT_ALL | CONTEXT_XSTATE, NULL, &m, on);
  printf("InitializeContext bytes: %lu, of the enabled features: %lu, a CONTEXT: %d\n", n, m, (int)sizeof(CONTEXT));
  fflush(stdout);
  AddVectoredExceptionHandler(1, seen);
  faults(); reads(); return 1;
}

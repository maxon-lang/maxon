// Built with -fomit-frame-pointer: a function that calls has no compact form, so its row sends the unwinder to its entry of
// __eh_frame.
int frames_depth(void);

__attribute__((noinline)) int frames_dwarf_depth(int calls) {
    int depth = calls == 0 ? frames_depth() : frames_dwarf_depth(calls - 1);
    __asm__ volatile("" ::: "memory");
    return depth;
}

int frames_dwarf_gained(void) { return frames_dwarf_depth(3) - frames_dwarf_depth(1); }

// The third member of hand_link.lib: what the weak external link_found is searched for by. The command lines are in
// hand_link_a.s.
    .text
    .globl link_found
link_found:
    int3
    retq

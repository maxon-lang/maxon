// The second member of hand_rel.lib: SECTION and SECREL outside a debug section. The command lines are in hand_rel.asm.
    .section .data$sections,"dw"
    .globl rel_sections
rel_sections:
    .secidx rel_cell
    .secrel32 rel_cell

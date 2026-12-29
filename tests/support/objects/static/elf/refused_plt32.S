// R_AARCH64_PLT32, which C++ tables of relative virtual functions have.
	.section	.rodata, "a", %progbits
	.globl	refused_plt32
refused_plt32:
	.word	refused_target@PLT - .
	.section	.note.GNU-stack, "", %progbits

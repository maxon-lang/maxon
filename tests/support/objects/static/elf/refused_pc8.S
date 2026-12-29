// A distance of 8 bits, which arm64 has no relocation for.
	.data
	.globl	refused_pc8
refused_pc8:
	.byte	refused_target - .
	.section	.note.GNU-stack, "", @progbits

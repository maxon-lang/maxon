// A distance of 16 bits.
	.data
	.globl	refused_pc16
refused_pc16:
	.2byte	refused_target - .
	.section	.note.GNU-stack, "", %progbits

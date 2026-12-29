// The size of a symbol, of 64 bits.
	.data
	.globl	refused_size64
refused_size64:
	.quad	refused_target@SIZE
	.section	.note.GNU-stack, "", @progbits

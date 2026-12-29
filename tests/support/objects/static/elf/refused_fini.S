// A piece of C's own end.
	.section	.fini, "ax", %progbits
	.globl	refused_fini
refused_fini:
	ret
	.section	.note.GNU-stack, "", %progbits

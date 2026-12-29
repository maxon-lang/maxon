// A piece of C's own start, which only crti.o completes.
	.section	.init, "ax", %progbits
	.globl	refused_init
refused_init:
	ret
	.section	.note.GNU-stack, "", %progbits

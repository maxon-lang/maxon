// An address of 16 bits in data.
	.data
	.globl	nopic_word16
nopic_word16:
#ifdef __aarch64__
	.hword	nopic_target
#else
	.word	nopic_target
#endif
	.section	.note.GNU-stack, "", %progbits

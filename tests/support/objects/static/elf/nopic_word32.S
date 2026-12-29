// An address of 32 bits in data.
	.data
	.globl	nopic_word32
nopic_word32:
#ifdef __aarch64__
	.word	nopic_target
#else
	.long	nopic_target
#endif
	.section	.note.GNU-stack, "", %progbits

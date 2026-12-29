// An address of 8 bits in data, which arm64 has no relocation for.
	.data
	.globl	nopic_word8
nopic_word8:
	.byte	nopic_target
	.section	.note.GNU-stack, "", %progbits

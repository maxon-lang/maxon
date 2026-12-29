// R_X86_64_GOTPCREL64, which no compiler here writes.
	.data
	.globl	large_pic_gotpcrel64
large_pic_gotpcrel64:
	.quad	large_pic_target@GOTPCREL
	.section	.note.GNU-stack, "", @progbits

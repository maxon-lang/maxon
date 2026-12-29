// R_X86_64_GOTPC32, which no compiler here writes.
	.text
	.globl	large_pic_gotpc32
large_pic_gotpc32:
	leaq	_GLOBAL_OFFSET_TABLE_(%rip), %rax
	ret
	.section	.note.GNU-stack, "", @progbits

// R_X86_64_GOT32, which no compiler here writes.
	.text
	.globl	large_pic_got32
large_pic_got32:
	movl	large_pic_target@GOT(%rbx), %eax
	ret
	.section	.note.GNU-stack, "", @progbits

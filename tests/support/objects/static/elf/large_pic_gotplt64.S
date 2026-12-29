// R_X86_64_GOTPLT64, which no compiler here writes.
	.text
	.globl	large_pic_gotplt64
large_pic_gotplt64:
	movabsq	$large_pic_target@GOTPLT, %rax
	ret
	.section	.note.GNU-stack, "", @progbits

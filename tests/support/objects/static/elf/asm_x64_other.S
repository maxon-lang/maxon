#include "by.h"

	.text
	.globl	N(asm_zero)
	.type	N(asm_zero), @function
N(asm_zero):
	movl	$5, %eax
	ret
	.size	N(asm_zero), . - N(asm_zero)

	.globl	N(asm_other)
	.type	N(asm_other), @function
N(asm_other):
	movq	%rdi, %rax
	ret
	.size	N(asm_other), . - N(asm_other)

	.data
	.p2align	3
	.globl	N(asm_numbers)
	.type	N(asm_numbers), @object
N(asm_numbers):
	.quad	1, 20, 300, 4000
	.size	N(asm_numbers), . - N(asm_numbers)

	.section	.note.GNU-stack, "", @progbits

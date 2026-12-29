// The common symbol of x64's large model, and its sum of eight words.
#include "by.h"

	.largecomm N(common_huge), 65536, 32

	.text
	.globl	N(common_huge_sum)
	.type	N(common_huge_sum), @function
N(common_huge_sum):
	leaq	N(common_huge)(%rip), %rdx
	xorl	%eax, %eax
	movl	$8, %ecx
1:	addq	(%rdx), %rax
	addq	$8, %rdx
	decl	%ecx
	jnz	1b
	ret
	.size	N(common_huge_sum), . - N(common_huge_sum)

	.section	.note.GNU-stack, "", @progbits

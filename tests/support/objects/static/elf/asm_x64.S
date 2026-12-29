// Hand-written code of x64, as an old library has it.
#include "by.h"

	.text
	.globl	N(asm_add)
	.type	N(asm_add), @function
N(asm_add):
	.cfi_startproc
	leaq	(%rdi, %rsi), %rax
	ret
	.cfi_endproc
	.size	N(asm_add), . - N(asm_add)

// A conditional jump and a jump to another member, and the address of its data by each way.
	.globl	N(asm_pick)
	.type	N(asm_pick), @function
N(asm_pick):
	cmpq	$0, %rdi
	je	N(asm_zero)
	cmpq	$1, %rdi
	jne	N(asm_other)
	leaq	N(asm_numbers)(%rip), %rax
	movq	8(%rax), %rax
	addq	N(asm_numbers)+16(%rip), %rax
	ret
	.size	N(asm_pick), . - N(asm_pick)

// The number that the word of data points to, found through the word that holds its address.
	.globl	N(asm_indirect)
	.type	N(asm_indirect), @function
N(asm_indirect):
	movq	N(asm_numbers)@GOTPCREL(%rip), %rax
	movq	N(asm_pointer)(%rip), %rcx
	movq	(%rax), %rax
	addq	(%rcx), %rax
	ret
	.size	N(asm_indirect), . - N(asm_indirect)

// The number that stands a stated distance from a word, by distances of 32 and of 64 bits.
	.globl	N(asm_distances)
	.type	N(asm_distances), @function
N(asm_distances):
	leaq	short_way(%rip), %rax
	movslq	(%rax), %rcx
	movq	(%rax, %rcx), %rdx
	leaq	long_way(%rip), %rax
	movq	(%rax), %rcx
	addq	(%rax, %rcx), %rdx
	movq	%rdx, %rax
	ret
	.size	N(asm_distances), . - N(asm_distances)

// A frame that says it is of a signal.
	.globl	N(asm_signal_frame)
	.type	N(asm_signal_frame), @function
N(asm_signal_frame):
	.cfi_startproc
	.cfi_signal_frame
	movl	$17, %eax
	ret
	.cfi_endproc
	.size	N(asm_signal_frame), . - N(asm_signal_frame)

// A group without the COMDAT flag is no group.
	.section	.text.grouped, "axG", @progbits, N(asm_group)
	.globl	N(asm_grouped)
N(asm_grouped):
	movl	$23, %eax
	ret

	.section	.rodata, "a", @progbits
	.p2align	3
short_way:
	.long	N(asm_numbers) - .
	.p2align	3
long_way:
	.quad	N(asm_numbers)+8 - .
	.reloc	., R_X86_64_NONE, N(asm_numbers)

	.data
	.p2align	3
N(asm_pointer):
	.quad	N(asm_numbers)+24

	.section	.note.GNU-stack, "", @progbits

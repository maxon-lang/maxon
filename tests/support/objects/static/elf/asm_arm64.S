// Hand-written code of arm64, with the branches and the loads that no compiler writes across sections.
#include "by.h"

	.text
	.globl	N(asm_add)
	.type	N(asm_add), %function
N(asm_add):
	.cfi_startproc
	add	x0, x0, x1
	ret
	.cfi_endproc
	.size	N(asm_add), . - N(asm_add)

// A conditional branch and a branch on a bit to another member, and its data by adr, adrp and a literal load.
	.globl	N(asm_pick)
	.type	N(asm_pick), %function
N(asm_pick):
	cbz	x0, N(asm_zero)
	tbnz	x0, #1, N(asm_other)
	cmp	x0, #1
	b.ne	N(asm_other)
	adrp	x1, :pg_hi21_nc:N(asm_numbers)
	add	x1, x1, :lo12:N(asm_numbers)
	ldr	x0, [x1, #8]
	adrp	x1, N(asm_numbers)+16
	ldr	x2, [x1, :lo12:N(asm_numbers)+16]
	add	x0, x0, x2
	ret
	.size	N(asm_pick), . - N(asm_pick)

// The number that the word of data points to, found through the word that holds its address.
	.globl	N(asm_indirect)
	.type	N(asm_indirect), %function
N(asm_indirect):
	adrp	x1, :got:N(asm_numbers)
	ldr	x1, [x1, :got_lo12:N(asm_numbers)]
	adr	x2, pointer
	ldr	x2, [x2]
	ldr	x0, [x1]
	ldr	x3, [x2]
	add	x0, x0, x3
	ret
	.size	N(asm_indirect), . - N(asm_indirect)

// The number that stands a stated distance from a word, by distances of 32 and of 64 bits.
	.globl	N(asm_distances)
	.type	N(asm_distances), %function
N(asm_distances):
	adr	x1, short_way
	ldrsw	x2, [x1]
	ldr	x0, [x1, x2]
	adr	x1, long_way
	ldr	x2, [x1]
	ldr	x3, [x1, x2]
	add	x0, x0, x3
	ret
	.size	N(asm_distances), . - N(asm_distances)

// Words of another section by a literal load.
	.globl	N(asm_literal)
	.type	N(asm_literal), %function
N(asm_literal):
	ldr	x0, N(asm_numbers)+24
	ret
	.size	N(asm_literal), . - N(asm_literal)

// A frame that says it is of a signal.
	.globl	N(asm_signal_frame)
	.type	N(asm_signal_frame), %function
N(asm_signal_frame):
	.cfi_startproc
	.cfi_signal_frame
	mov	w0, #17
	ret
	.cfi_endproc
	.size	N(asm_signal_frame), . - N(asm_signal_frame)

// A jump and a call to another member.
	.globl	N(asm_jump)
	.type	N(asm_jump), %function
N(asm_jump):
	b	N(asm_zero)
	.size	N(asm_jump), . - N(asm_jump)

// A group without the COMDAT flag is no group.
	.section	.text.grouped, "axG", %progbits, N(asm_group)
	.globl	N(asm_grouped)
N(asm_grouped):
	mov	w0, #23
	ret

	.section	.rodata, "a", %progbits
	.p2align	3
short_way:
	.word	N(asm_numbers) - .
	.p2align	3
long_way:
	.xword	N(asm_numbers)+8 - .
	.reloc	., R_AARCH64_NONE, N(asm_numbers)

	.data
	.p2align	3
pointer:
	.xword	N(asm_numbers)+24

	.section	.note.GNU-stack, "", %progbits

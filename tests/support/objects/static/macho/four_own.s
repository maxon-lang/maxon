// Two personality routines of this library's own, each with a function, beside the C and the C++ one of the other members: four
// in all.
	.section __TEXT,__text,regular,pure_instructions

	.globl	_four_personality_first
	.p2align 2
_four_personality_first:
	mov	w0, #8
	ret

	.globl	_four_personality_second
	.p2align 2
_four_personality_second:
	mov	w0, #8
	ret

	.globl	_four_first
	.p2align 2
_four_first:
	.cfi_startproc
	.cfi_personality 155, _four_personality_first
	stp	x29, x30, [sp, #-16]!
	mov	x29, sp
	.cfi_def_cfa w29, 16
	.cfi_offset w30, -8
	.cfi_offset w29, -16
	ldp	x29, x30, [sp], #16
	ret
	.cfi_endproc

	.globl	_four_second
	.p2align 2
_four_second:
	.cfi_startproc
	.cfi_personality 155, _four_personality_second
	stp	x29, x30, [sp, #-16]!
	mov	x29, sp
	.cfi_def_cfa w29, 16
	.cfi_offset w30, -8
	.cfi_offset w29, -16
	ldp	x29, x30, [sp], #16
	ret
	.cfi_endproc

.subsections_via_symbols

// An object without MH_SUBSECTIONS_VIA_SYMBOLS, which no section of is cut: absolute names, a weak definition inside a run of
// code, distances of 4 bytes, and a branch with an addend to another member.
	.section __TEXT,__text,regular,pure_instructions

	.globl	_asm_flat_value
	.p2align 2
_asm_flat_value:
	mov	x0, #11
	ret

	.globl	_asm_flat_weak
	.weak_definition _asm_flat_weak
_asm_flat_weak:
	mov	x0, #12
	ret

// The number and one, by a branch past a start in the other member.
	.globl	_asm_flat_after
_asm_flat_after:
	b	_asm_add+8

	.section __DATA,__data
	.globl	_asm_flat_number
	.p2align 3
_asm_flat_number:
	.quad	13

	.globl	_asm_flat_words
_asm_flat_words:
	.long	_asm_flat_number - _asm_flat_words
	.long	_asm_flat_value - _asm_flat_words
	.quad	_asm_secret

	.globl	_asm_answer
_asm_answer = 42

	.private_extern _asm_secret
	.globl	_asm_secret
_asm_secret = 43

	.comm	_asm_common, 24, 3

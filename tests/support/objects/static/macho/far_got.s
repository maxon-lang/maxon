// The address of the word of a name in 8 bytes, which ld refuses.
	.section __DATA,__data
	.p2align 3
	.globl	_far_got
_far_got:
	.quad	_far_target@GOT

.subsections_via_symbols

// The distance of two names, neither of them where the word stands.
	.section __DATA,__data
	.p2align 3
	.globl	_far_distance
_far_distance:
	.quad	_far_end - _far_start

.subsections_via_symbols

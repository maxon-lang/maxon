// A signed absolute address that a move instruction takes, which no compiler here writes.
	.text
	.globl	large_movw_signed
large_movw_signed:
	movz	x0, #:abs_g0_s:large_target
	ret
	.section	.note.GNU-stack, "", %progbits

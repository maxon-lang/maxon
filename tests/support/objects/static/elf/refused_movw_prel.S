// A distance that a move instruction takes.
	.text
	.globl	refused_movw_prel
refused_movw_prel:
	movz	x0, #:prel_g0:refused_target
	ret
	.section	.note.GNU-stack, "", %progbits

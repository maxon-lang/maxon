// A list of terminators, which ld links and dyld never runs.
	.section __TEXT,__text,regular,pure_instructions
	.p2align 2
_at_end:
	ret

	.section __DATA,__mod_term_func,mod_term_funcs
	.p2align 3
	.quad	_at_end

	.section __DATA,__data
	.globl	_terminators_cell
_terminators_cell:
	.quad	1

.subsections_via_symbols

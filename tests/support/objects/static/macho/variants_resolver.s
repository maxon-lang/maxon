// A name whose value dyld asks a function for.
	.section __TEXT,__text,regular,pure_instructions
	.globl	_variants_resolved
	.symbol_resolver _variants_resolved
	.p2align 2
_variants_resolved:
	ret

.subsections_via_symbols

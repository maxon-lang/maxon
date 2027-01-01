// A function written in assembly, whose debug information an assembler makes: it states no types. build.sh records the
// commands.

	.text
	.globl use_asm
	.type use_asm, @function
use_asm:
	movl (%rdi), %eax
	ret
	.size use_asm, . - use_asm
	.section .note.GNU-stack, "", @progbits

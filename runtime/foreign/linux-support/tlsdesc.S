/* The resolver of the descriptor of a thread-local variable of a static library: the descriptor's second word is what is
 * added to the thread pointer to reach the variable, which the link knows. It changes no register but the result's, as the
 * code that calls a descriptor counts on. */

	.section .text.__maxon_tlsdesc_static,"ax",%progbits
	.globl __maxon_tlsdesc_static
	.hidden __maxon_tlsdesc_static
	.type __maxon_tlsdesc_static,%function
	.p2align 4
__maxon_tlsdesc_static:
	.cfi_startproc
#if defined(__x86_64__)
	movq 8(%rax), %rax
#else
	ldr x0, [x0, #8]
#endif
	ret
	.cfi_endproc
	.size __maxon_tlsdesc_static, . - __maxon_tlsdesc_static

	.section .note.GNU-stack,"",%progbits

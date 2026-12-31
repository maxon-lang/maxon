// What the first word of a thread-local variable's descriptor holds the address of, in place of dyld's own (dyld's
// threadLocalHelpers.s), which knows nothing of a part. Code calls it with the descriptor's address in x0, and it answers the
// address of the calling thread's variable: the thread's block (threads.c) and the descriptor's third word, the variable's
// place in the block.
//
// The compiler counts on every register but x0, x16, x17, x30 and the flags being kept, the whole of q0 to q31 too (LLVM's
// CSR_Darwin_AArch64_TLS), where C keeps only the low halves of q8 to q15.

	.section __TEXT,__text,regular,pure_instructions
	.globl __tlv_bootstrap
	.weak_definition __tlv_bootstrap
	.p2align 4
__tlv_bootstrap:
	.cfi_startproc
	// The key's slot is a word of the array that tpidrro_el0 points at. Some releases keep a number in the low bits.
	adrp x16, ___maxon_thread_key@PAGE
	ldr x16, [x16, ___maxon_thread_key@PAGEOFF]
	mrs x17, TPIDRRO_EL0
	and x17, x17, #-8
	ldr x17, [x17, x16, lsl #3]
	cbz x17, Lfirst_access
	ldr x16, [x0, #16]
	add x0, x17, x16
	ret

Lfirst_access:
	stp x29, x30, [sp, #-16]!
	mov x29, sp
	.cfi_def_cfa w29, 16
	.cfi_offset w30, -8
	.cfi_offset w29, -16
	sub sp, sp, #640
	stp x0, x1, [sp]
	stp x2, x3, [sp, #16]
	stp x4, x5, [sp, #32]
	stp x6, x7, [sp, #48]
	stp x8, x9, [sp, #64]
	stp x10, x11, [sp, #80]
	stp x12, x13, [sp, #96]
	stp x14, x15, [sp, #112]
	stp q0, q1, [sp, #128]
	stp q2, q3, [sp, #160]
	stp q4, q5, [sp, #192]
	stp q6, q7, [sp, #224]
	stp q8, q9, [sp, #256]
	stp q10, q11, [sp, #288]
	stp q12, q13, [sp, #320]
	stp q14, q15, [sp, #352]
	stp q16, q17, [sp, #384]
	stp q18, q19, [sp, #416]
	stp q20, q21, [sp, #448]
	stp q22, q23, [sp, #480]
	stp q24, q25, [sp, #512]
	stp q26, q27, [sp, #544]
	stp q28, q29, [sp, #576]
	stp q30, q31, [sp, #608]

	bl ___maxon_thread_block

	ldp x16, x1, [sp]
	ldr x16, [x16, #16]
	add x0, x0, x16
	ldp x2, x3, [sp, #16]
	ldp x4, x5, [sp, #32]
	ldp x6, x7, [sp, #48]
	ldp x8, x9, [sp, #64]
	ldp x10, x11, [sp, #80]
	ldp x12, x13, [sp, #96]
	ldp x14, x15, [sp, #112]
	ldp q0, q1, [sp, #128]
	ldp q2, q3, [sp, #160]
	ldp q4, q5, [sp, #192]
	ldp q6, q7, [sp, #224]
	ldp q8, q9, [sp, #256]
	ldp q10, q11, [sp, #288]
	ldp q12, q13, [sp, #320]
	ldp q14, q15, [sp, #352]
	ldp q16, q17, [sp, #384]
	ldp q18, q19, [sp, #416]
	ldp q20, q21, [sp, #448]
	ldp q22, q23, [sp, #480]
	ldp q24, q25, [sp, #512]
	ldp q26, q27, [sp, #544]
	ldp q28, q29, [sp, #576]
	ldp q30, q31, [sp, #608]
	mov sp, x29
	ldp x29, x30, [sp], #16
	ret
	.cfi_endproc

	.subsections_via_symbols

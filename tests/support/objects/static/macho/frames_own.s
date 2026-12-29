// A function with a personality routine of this library's own, which its entry of call frames names. The routine answers that
// the unwinding goes on.
	.section __TEXT,__text,regular,pure_instructions

	.globl	_frames_personality
	.p2align 2
_frames_personality:
	.cfi_startproc
	mov	w0, #8
	ret
	.cfi_endproc

	.globl	_frames_owned
	.p2align 2
_frames_owned:
	.cfi_startproc
	.cfi_personality 155, _frames_personality
	stp	x29, x30, [sp, #-16]!
	mov	x29, sp
	.cfi_def_cfa w29, 16
	.cfi_offset w30, -8
	.cfi_offset w29, -16
	bl	_frames_depth
	ldp	x29, x30, [sp], #16
	ret
	.cfi_endproc

.subsections_via_symbols

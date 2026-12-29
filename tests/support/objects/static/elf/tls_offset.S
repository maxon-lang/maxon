// The offsets of a thread-local variable as words of data, which no compiler writes outside debug information.
	.data
	.globl	tls_offsets
tls_offsets:
	.quad	tls_elsewhere@DTPOFF
	.quad	tls_elsewhere@TPOFF
	.section	.note.GNU-stack, "", @progbits

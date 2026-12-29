// An unwind entry whose code has no relocation into a section of this object: it names another object's function.
	.text
	.globl	refused_frame_code
refused_frame_code:
	ret

	.section	.eh_frame, "a", %progbits
	.p2align	3
common_entry:
	.4byte	common_end - common_start
common_start:
	.4byte	0
	.byte	1
	.asciz	"zR"
	.uleb128	1
	.sleb128	-4
#ifdef __aarch64__
	.byte	30
#else
	.byte	16
#endif
	.uleb128	1
	.byte	0x1b
	.p2align	3
common_end:
	.4byte	entry_end - entry_start
entry_start:
	.4byte	. - common_entry
	.4byte	refused_frame_elsewhere - .
	.4byte	4
	.uleb128	0
	.p2align	3
entry_end:
	.section	.note.GNU-stack, "", %progbits

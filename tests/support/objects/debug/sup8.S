// DW_FORM_ref_sup8, which dwz writes only where a supplementary file is past 4 GiB: a DWARF 5 object whose unit imports a
// partial unit of a supplementary file and names its types in 8 bytes, and that file, made with -DSUPPLEMENT. The offsets
// into the supplementary file are those of its entries below. build.sh records the commands.

#define SUP_PARTIAL 0x0c
#define SUP_INT 0x0d
#define SUP_POINTER 0x2b

#define FORM_STRING 0x08
#define FORM_DATA1 0x0b
#define FORM_STRP 0x0e
#define FORM_REF4 0x13
#define FORM_FLAG_PRESENT 0x19
#define FORM_STRP_SUP 0x1d
#define FORM_REF_SUP8 0x24

#define ABBREVIATION(code, tag, children) .uleb128 code; .uleb128 tag; .byte children
#define ATTRIBUTE(name, form) .uleb128 name; .uleb128 form
#define LAST_ATTRIBUTE .byte 0, 0

	.section .debug_info,"",@progbits
	.long .Lunit_end - .Lunit_start
.Lunit_start:
	.short 5
#ifdef SUPPLEMENT
	.byte 3			// DW_UT_partial
#else
	.byte 1			// DW_UT_compile
#endif
	.byte 8
	.long 0

#ifdef SUPPLEMENT
	.uleb128 1		// SUP_PARTIAL
	.uleb128 2		// SUP_INT
	.asciz "int"
	.byte 5, 4
	.uleb128 3		// struct eight
	.long 1
	.byte 8
	.uleb128 4
	.asciz "a"
	.long SUP_INT
	.byte 0
	.uleb128 4
	.asciz "b"
	.long SUP_INT
	.byte 4
	.byte 0
	.uleb128 5		// SUP_POINTER, to struct eight
	.long 0x14
	.byte 0
#else
	.uleb128 1
	.asciz "sup8.c"
	.uleb128 2
	.quad SUP_PARTIAL
	.uleb128 3		// use_eight
	.long 7
	.quad SUP_INT
	.uleb128 4
	.asciz "r"
	.quad SUP_POINTER
	.byte 0
	.byte 0
#endif
.Lunit_end:

	.section .debug_abbrev,"",@progbits
#ifdef SUPPLEMENT
	ABBREVIATION(1, 0x3c, 1)
	LAST_ATTRIBUTE
	ABBREVIATION(2, 0x24, 0)
	ATTRIBUTE(0x03, FORM_STRING)
	ATTRIBUTE(0x3e, FORM_DATA1)
	ATTRIBUTE(0x0b, FORM_DATA1)
	LAST_ATTRIBUTE
	ABBREVIATION(3, 0x13, 1)
	ATTRIBUTE(0x03, FORM_STRP)
	ATTRIBUTE(0x0b, FORM_DATA1)
	LAST_ATTRIBUTE
	ABBREVIATION(4, 0x0d, 0)
	ATTRIBUTE(0x03, FORM_STRING)
	ATTRIBUTE(0x49, FORM_REF4)
	ATTRIBUTE(0x38, FORM_DATA1)
	LAST_ATTRIBUTE
	ABBREVIATION(5, 0x0f, 0)
	ATTRIBUTE(0x49, FORM_REF4)
	LAST_ATTRIBUTE
#else
	ABBREVIATION(1, 0x11, 1)
	ATTRIBUTE(0x03, FORM_STRING)
	LAST_ATTRIBUTE
	ABBREVIATION(2, 0x3d, 0)
	ATTRIBUTE(0x18, FORM_REF_SUP8)
	LAST_ATTRIBUTE
	ABBREVIATION(3, 0x2e, 1)
	ATTRIBUTE(0x3f, FORM_FLAG_PRESENT)
	ATTRIBUTE(0x03, FORM_STRP_SUP)
	ATTRIBUTE(0x49, FORM_REF_SUP8)
	LAST_ATTRIBUTE
	ABBREVIATION(4, 0x05, 0)
	ATTRIBUTE(0x03, FORM_STRING)
	ATTRIBUTE(0x49, FORM_REF_SUP8)
	LAST_ATTRIBUTE
#endif
	.byte 0

#ifdef SUPPLEMENT
	.section .debug_str,"MS",@progbits,1
	.byte 0
	.asciz "eight"		// 1
	.asciz "use_eight"	// 7
#endif

	.section .debug_sup,"",@progbits
	.short 5
#ifdef SUPPLEMENT
	.byte 1
	.asciz ""
#else
	.byte 0
	.asciz "sup8.sup"
#endif
	.uleb128 4
	.byte 0x5e, 0x08, 0x5e, 0x08

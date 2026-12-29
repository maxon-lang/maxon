// The forms that only an assembler writes, in an object that may be cut at its names: a branch with an addend, loads of every
// width with and without one, distances of 4 and 8 bytes from a place of the field's own section, alternate entries, weak
// definitions, linker options, a mark of data in code and a section of debugging data.
	.section __TEXT,__text,regular,pure_instructions

	.globl	_asm_add
	.p2align 2
_asm_add:
	add	x0, x0, x1
	ret

// A second entry into the code before it.
	.globl	_asm_add_one
	.alt_entry _asm_add_one
_asm_add_one:
	add	x0, x0, #1
	ret

// A branch past the start of a name: the number and one.
	.globl	_asm_calls
	.p2align 2
_asm_calls:
	b	_asm_add+8

// The sum of the cells of every width.
	.globl	_asm_cells_sum
	.p2align 2
_asm_cells_sum:
	adrp	x8, _asm_cells@PAGE
	ldrb	w0, [x8, _asm_cells@PAGEOFF]
	adrp	x8, _asm_cells+2@PAGE
	ldrh	w9, [x8, _asm_cells+2@PAGEOFF]
	add	w0, w0, w9
	adrp	x8, _asm_cells+4@PAGE
	ldr	w9, [x8, _asm_cells+4@PAGEOFF]
	add	w0, w0, w9
	adrp	x8, _asm_cells+8@PAGE
	ldr	x9, [x8, _asm_cells+8@PAGEOFF]
	add	x0, x0, x9
	adrp	x8, _asm_cells+16@PAGE
	ldr	q1, [x8, _asm_cells+16@PAGEOFF]
	fmov	x9, d1
	add	x0, x0, x9
	adrp	x8, _asm_cells@PAGE
	add	x8, x8, _asm_cells@PAGEOFF
	ldr	x9, [x8, #32]
	add	x0, x0, x9
	ret

// Numbers of another member, and of this one, each by the word that holds its address.
	.globl	_asm_indirect
	.p2align 2
_asm_indirect:
	adrp	x8, _asm_flat_number@GOTPAGE
	ldr	x8, [x8, _asm_flat_number@GOTPAGEOFF]
	ldr	x0, [x8]
	adrp	x8, _asm_cells@GOTPAGE
	ldr	x8, [x8, _asm_cells@GOTPAGEOFF]
	ldrb	w9, [x8]
	add	x0, x0, x9
	ret

// A weak definition with one name, then one with two.
	.globl	_asm_weak
	.weak_definition _asm_weak
	.p2align 2
_asm_weak:
	mov	x0, #7
	ret

	.globl	_asm_weak_two
	.weak_definition _asm_weak_two
	.p2align 4
_asm_weak_two:
	mov	x0, #8
	.globl	_asm_weak_inside
	.alt_entry _asm_weak_inside
_asm_weak_inside:
	ret

// What follows a weak definition, under two names, and a table among its instructions.
	.globl	_asm_after
	.globl	_asm_after_too
	.p2align 2
_asm_after:
_asm_after_too:
	adr	x8, Ltable
	ldr	w0, [x8, #4]
	ret
	.p2align 2
	.data_region jt32
Ltable:
	.long	5
	.long	6
	.end_data_region

	.private_extern _asm_hidden
	.globl	_asm_hidden
	.p2align 2
_asm_hidden:
	mov	x0, #9
	ret

	.globl	_asm_kept
	.no_dead_strip _asm_kept
_asm_kept:
	ret

	.section __TEXT,__literal8,8byte_literals
	.p2align 3
Lpi:
	.quad	0x400921fb54442d18

	.section __TEXT,__cstring,cstring_literals
l_asm_text:
	.asciz	"asm"

// The address of the text above, and the literal.
	.section __TEXT,__text,regular,pure_instructions
	.globl	_asm_text
	.p2align 2
_asm_text:
	adrp	x0, l_asm_text@PAGE
	add	x0, x0, l_asm_text@PAGEOFF
	ret

	.globl	_asm_pi
	.p2align 2
_asm_pi:
	adrp	x8, Lpi@PAGE
	ldr	d0, [x8, Lpi@PAGEOFF]
	ret

	.section __DATA,__data
	.globl	_asm_cells
	.p2align 4
_asm_cells:
	.byte	1
	.byte	0
	.short	2
	.long	3
	.quad	4
	.quad	5, 0
	.quad	6

// Addresses with addends, of this object's names, of another member's and of the system's.
	.globl	_asm_words
	.p2align 3
_asm_words:
	.quad	_asm_add
	.quad	_asm_add+8
	.quad	_asm_cells-8
	.quad	_asm_cells+16
	.quad	_asm_flat_number
	.quad	_puts
	.quad	_asm_answer

// Distances: from a name of this section and from the place of the field, of 4 and 8 bytes, to this section, to the code, to
// another member and to the word that holds an address.
	.globl	_asm_distances
	.p2align 3
_asm_distances:
	.long	_asm_cells - _asm_distances
	.long	_asm_add - .
	.long	_asm_flat_number - .
	.long	_asm_cells - . + 4
	.long	_puts@GOT - .
	.long	Lend - _asm_distances
	.quad	_asm_add - .
	.quad	_asm_cells - _asm_words
Lend:
	.quad	0

	.section __DWARF,__debug_info,regular,debug
	.long	1

	.linker_option "-lz"
	.linker_option "-framework", "CoreFoundation"

.subsections_via_symbols

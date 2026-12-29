// Members that the link of a program refuses, one for each switch of this file that a build of it turns on. MAPPED and BROKEN
// turn nothing on: the archives of those members are damaged once they are made.
#include "by.h"

#ifdef __aarch64__
#define CALL(name) bl name
#else
#define CALL(name) call name
#endif

#define FUNCTION(name) .globl name; .type name, %function; name:

	.section .note.GNU-stack, "", %progbits
	.text
FUNCTION(N(MEMBER))
	ret

// A section of a type that is not known.
#ifdef ODD_SECTION
	.section .odd, "a", %0x70000009
	.quad 0
#endif

// A symbol that stands past the end of its section.
#ifdef SYMBOL_PAST
	.data
	.quad 0
	.globl past
	past = . + 64
#endif

// Thread-local storage of MemorySanitizer's.
#ifdef MEMORY_SANITIZER
	.text
#ifdef __aarch64__
	adrp x0, :gottprel:__msan_param_tls
	ldr x0, [x0, :gottprel_lo12:__msan_param_tls]
#else
	movq __msan_param_tls@GOTTPOFF(%rip), %rax
#endif
	ret
#endif

// A table of constructors that holds half an entry.
#ifdef SHORT_TABLE
	.section .init_array, "aw"
	.long 0
#endif

// A variable of the C library that is called as a function.
#ifdef CALLS_DATA
	.text
	CALL(stdout)
	ret
#endif

// A word of data that holds the address of a place in a section that no image holds.
#ifdef UNPLACED
	.section .note.unplaced, "", %note
note_here:
	.long 1
	.data
	.quad note_here
#endif

// More alignment than a part of an image gives.
#ifdef ALIGNED
	.data
	.balign 8192
	.quad 1
#endif

// An instruction of arm64 that reaches a place farther off than it can.
#ifdef FAR_OFF
	.text
	adr x0, far_one
	ret
	.bss
	.skip 2 << 20
far_one:
	.skip 8
#endif

// More memory than the static libraries of a program may take, alone or with another type's.
#ifdef ZEROS
	.bss
	.skip ZEROS
#endif

// A name that another member of the library defines too.
#ifdef DEFINES_TWICE
	.text
FUNCTION(twice_defined)
	ret
#endif

// Names that are reserved for the compiler's own.
#ifdef DEFINES_START
	.text
FUNCTION(__maxon_part_start)
	ret
#endif
#ifdef DEFINES_DSO_HANDLE
	.data
	.globl __dso_handle
__dso_handle:
	.quad 0
#endif

// What the start of a whole C program is.
#ifdef DEFINES_LIBC_START
	.text
FUNCTION(__libc_start_main)
	ret
#endif

// Names that nothing has, by what makes C ask for them.
#ifdef ASKS_SANITIZERS
	.text
	CALL(__asan_report_load4)
	CALL(__hwasan_load4)
	CALL(__tsan_read4)
	CALL(__msan_init)
#endif
#ifdef ASKS_CHECKS
	.text
	CALL(__safestack_init)
	CALL(__ubsan_handle_add_overflow)
	CALL(__sanitizer_cov_trace_pc)
	CALL(llvm_gcda_start_file)
#endif
#ifdef ASKS_PROFILES
	.text
	CALL(__gcov_init)
	CALL(__llvm_profile_instrument_target)
	CALL(mcount)
	CALL(__cyg_profile_func_enter)
#endif
#ifdef ASKS_RUNTIMES
	.text
	CALL(__morestack)
	CALL(__pthread_register_cancel)
	CALL(GOMP_parallel)
	CALL(__bid_adddd3)
#endif
#ifdef ASKS_PROCESSOR
	.text
	CALL(__cpu_indicator_init)
#endif
#ifdef ASKS_GLIBC
	.text
	CALL(gnu_get_libc_version)
	CALL(crypt)
#endif
#ifdef ASKS_HELPERS
	.text
	CALL(_Unwind_Resume)
	CALL(__multf3)
	CALL(pthread_atfork)
	CALL(__start_maxon_rows)
#endif
#ifdef ASKS_NEAR
	.text
	CALL(measure_al)
	CALL(measure_cxx)
#endif
#ifdef DEFINES_NEAR
	.text
FUNCTION(measure_all)
	ret
FUNCTION(_Z11measure_cxxv)
	ret
#endif
#ifdef ASKS_C_LIBRARY
	.text
	CALL(nobody_in_the_c_library)
#endif

; The pointers through which code that was compiled with /guard:cf or /guard:xfg calls and checks its calls through a
; pointer. A part has no table of the calls that may be made, so a dispatch goes where it is sent, its target in RAX, and
; a check returns, which keeps every register.

.code

guard_dispatch PROC PRIVATE
        jmp     rax
guard_dispatch ENDP

guard_check PROC PRIVATE
        ret
guard_check ENDP

.const

PUBLIC __guard_check_icall_fptr, __guard_dispatch_icall_fptr
PUBLIC __guard_xfg_check_icall_fptr, __guard_xfg_dispatch_icall_fptr, __guard_xfg_table_dispatch_icall_fptr

__guard_check_icall_fptr                DQ guard_check
__guard_dispatch_icall_fptr             DQ guard_dispatch
__guard_xfg_check_icall_fptr            DQ guard_check
__guard_xfg_dispatch_icall_fptr         DQ guard_dispatch
__guard_xfg_table_dispatch_icall_fptr   DQ guard_dispatch

END

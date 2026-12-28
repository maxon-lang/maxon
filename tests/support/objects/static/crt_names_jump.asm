; The second member of crt_names.lib, whose commands crt_names.c gives: a call of to(x) through each of the pointers by
; which code of /guard:xfg calls, the target in RAX.
EXTERN __guard_xfg_dispatch_icall_fptr:QWORD
EXTERN __guard_xfg_table_dispatch_icall_fptr:QWORD

PUBLIC names_jump, names_table_jump

.code

names_jump PROC
        mov     rax, rcx
        mov     ecx, edx
        jmp     qword ptr [__guard_xfg_dispatch_icall_fptr]
names_jump ENDP

names_table_jump PROC
        mov     rax, rcx
        mov     ecx, edx
        jmp     qword ptr [__guard_xfg_table_dispatch_icall_fptr]
names_table_jump ENDP

END

; __security_check_cookie: a /GS function calls it at its end with the cookie of its frame in RCX, while its return
; value is in RAX or XMM0, so nothing but the flags may change. A cookie that is not the process's ends the process at
; once: the stack is overwritten, and no handler may run over it.

fail_stack_cookie EQU 2         ; FAST_FAIL_STACK_COOKIE_CHECK_FAILURE

EXTERN __security_cookie:QWORD

.code

__security_check_cookie PROC
        cmp     rcx, __security_cookie
        jne     broken
        ret
broken:
        mov     ecx, fail_stack_cookie
        int     29h
__security_check_cookie ENDP

END

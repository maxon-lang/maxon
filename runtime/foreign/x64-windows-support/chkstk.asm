; __chkstk: before a function takes more than a page of stack, touch each page between the lowest committed one and
; the new stack pointer, highest first, so that the guard page is always the next one touched. RAX holds the bytes and
; is kept, as is every register but the flags; R10 and R11 are saved, since the caller may hold arguments nowhere else
; but the registers. __chkstk is another name of the routine here, so that a library's own comes before it.

stack_limit EQU 10h             ; The TEB's field with the lowest committed address of the stack.
page_bytes  EQU 1000h

.code

ALIAS <__chkstk> = <__maxon_chkstk>

__maxon_chkstk PROC FRAME
        sub     rsp, 16
        .allocstack 16
        .endprolog
        mov     [rsp], r10
        mov     [rsp+8], r11

        xor     r11, r11
        lea     r10, [rsp+24]           ; the stack pointer as the caller had it
        sub     r10, rax                ; where it is to go
        cmovb   r10, r11                ; below zero: probe down to the bottom, which faults

        mov     r11, gs:[stack_limit]
        cmp     r10, r11
        jae     probed
        and     r10w, 0F000h
next_page:
        lea     r11, [r11-page_bytes]
        test    byte ptr [r11], 0
        cmp     r11, r10
        ja      next_page

probed:
        mov     r10, [rsp]
        mov     r11, [rsp+8]
        add     rsp, 16
        ret
__maxon_chkstk ENDP

END

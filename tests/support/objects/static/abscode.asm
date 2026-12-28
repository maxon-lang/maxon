; The member of abscode.lib: an absolute address in code, which is refused. MSVC tools 14.52.37032, in this folder:
;   ml64 /nologo /c /Brepro abscode.asm
;   llvm-objcopy --remove-section=.debug$S abscode.obj
;   lib /Brepro /OUT:abscode.lib abscode.obj
; ml64 names the object by its full path in .debug$S and writes the time of the run into the header, so each object is
; then stripped of .debug$S and the four bytes at offset 4 are set to 0.
PUBLIC abs_code, abs_cell
.data
abs_cell DD 0
.code
abs_code PROC
    mov rax, OFFSET abs_cell
    ret
abs_code ENDP
END

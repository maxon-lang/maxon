; The member of badreloc.lib: a relocation of an unknown number, which is refused. After assembling, the type of its one
; relocation, the two bytes at offset 0x74 of the stripped badreloc.obj, which hold 4, is set to 200.
; MSVC tools 14.52.37032, in this folder:
;   ml64 /nologo /c /Brepro badreloc.asm
;   llvm-objcopy --remove-section=.debug$S badreloc.obj
;   lib /Brepro /OUT:badreloc.lib badreloc.obj
; ml64 names the object by its full path in .debug$S and writes the time of the run into the header, so each object is
; then stripped of .debug$S and the four bytes at offset 4 are set to 0.
PUBLIC bad_user, bad_cell
.data
bad_cell DD 0
.code
bad_user PROC
    lea rax, bad_cell
    ret
bad_user ENDP
END

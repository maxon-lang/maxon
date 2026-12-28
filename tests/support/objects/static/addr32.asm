; The member of addr32.lib: a 32-bit absolute address, which is refused. MSVC tools 14.52.37032, in this folder:
;   ml64 /nologo /c /Brepro addr32.asm
;   llvm-objcopy --remove-section=.debug$S addr32.obj
;   lib /Brepro /OUT:addr32.lib addr32.obj
; ml64 names the object by its full path in .debug$S and writes the time of the run into the header, so each object is
; then stripped of .debug$S and the four bytes at offset 4 are set to 0.
PUBLIC addr32_cell
.data
addr32_cell DD 0
    dd OFFSET addr32_cell
END

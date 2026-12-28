; The member of hand_rel35.lib: REL32_3 and REL32_5, which no instruction and no assembler makes. ml64 writes REL32 for each
; lea, and after assembling, the type of the relocation of the first lea is set to 7 (REL32_3) and that of the second to 9
; (REL32_5): the two bytes at offsets 0x7B and 0x85 of the stripped hand_rel35.obj, which each hold 4.
; MSVC tools 14.52.37032, in this folder:
;   ml64 /nologo /c /Brepro hand_rel35.asm
;   llvm-objcopy --remove-section=.debug$S hand_rel35.obj
;   lib /Brepro /OUT:hand_rel35.lib hand_rel35.obj
; ml64 names the object by its full path in .debug$S and writes the time of the run into the header, so each object is
; then stripped of .debug$S and the four bytes at offset 4 are set to 0.
PUBLIC rel35_user, rel35_cell
.data
rel35_cell DD 0
.code
rel35_user PROC
    lea rax, rel35_cell
    lea rcx, rel35_cell
    ret
rel35_user ENDP
END

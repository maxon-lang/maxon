; The first member of hand_rel.lib, with hand_sect.s the second: REL32_1, REL32_2 and REL32_4 by stores of each width,
; ADDR64 and ADDR32NB in data, SECREL outside a debug section and a weak external of the ALIAS kind.
; MSVC tools 14.52.37032 and clang 21.1.5, in this folder:
;   ml64 /nologo /c /Brepro hand_rel.asm
;   llvm-objcopy --remove-section=.debug$S hand_rel.obj
;   clang --target=x86_64-pc-windows-msvc -mno-incremental-linker-compatible -c hand_sect.s
;   lib /Brepro /OUT:hand_rel.lib hand_rel.obj hand_sect.o
; ml64 names the object by its full path in .debug$S and writes the time of the run into the header, so each object is
; then stripped of .debug$S and the four bytes at offset 4 are set to 0.
ALIAS <weak_alias> = <rel_other>
PUBLIC rel_user, rel_cell, rel_other
.data
rel_cell DD 0
    dq OFFSET rel_other
    dd IMAGEREL rel_other
    dd SECTIONREL rel_other
.code
rel_other PROC
    ret
rel_other ENDP
rel_user PROC
    mov byte ptr [rel_cell], 1
    mov word ptr [rel_cell], 1
    mov dword ptr [rel_cell], 1
    lea rax, rel_cell
    call weak_alias
    ret
rel_user ENDP
END

#!/bin/sh
# Builds every container of shapes.c + shapes_other.c that this machine can make, into out/. Run in this folder.
# Made with gcc 13.3.0, GNU binutils 2.42, clang/lld/llvm 18.1.3, dwz 0.15 (Ubuntu 24.04, x86_64).
set -eu
cd "$(dirname "$0")"
rm -rf out
mkdir -p out/elf-x64 out/elf-arm64 out/macho out/coff
export SOURCE_DATE_EPOCH=0 ZERO_AR_DATE=1

C="-std=c11 -O0 -ffreestanding -fno-stack-protector -fno-asynchronous-unwind-tables"
GCC="gcc $C -gno-record-gcc-switches -fdebug-prefix-map=$PWD=."
CLANG="clang -Qunused-arguments $C -ffile-compilation-dir=."
SO="-shared -fPIC -nostdlib -Wl,--hash-style=gnu -Wl,-z,noseparate-code -Wl,-z,max-page-size=0x1000"
E=out/elf-x64
A=out/elf-arm64

# ---- ELF x86_64: relocatable, static, shared; DWARF 4 and 5
for cc in gcc clang; do
  if [ $cc = gcc ]; then CC="$GCC"; LD=""; else CC="$CLANG"; LD="-fuse-ld=lld"; fi
  for v in 4 5; do
    n=$E/$cc-dw$v
    $CC -gdwarf-$v -fPIC -c shapes.c -o $n-shapes.o
    $CC -gdwarf-$v -fPIC -c shapes_other.c -o $n-other.o
    llvm-ar rcsD $n.a $n-shapes.o $n-other.o
    $CC -gdwarf-$v $SO $LD -Wl,--build-id=sha1 -o $n.so shapes.c shapes_other.c

    # split DWARF: the .dwo of each unit, the .so that names them, and the package of both
    $CC -gdwarf-$v -gsplit-dwarf -fPIC -c shapes.c -o $n-split-shapes.o
    $CC -gdwarf-$v -gsplit-dwarf -fPIC -c shapes_other.c -o $n-split-other.o
    $CC $SO $LD -Wl,--build-id=sha1 -o $n-split.so $n-split-shapes.o $n-split-other.o
    # llvm-dwp 18 never ends on the DWARF 5 .dwo of gcc 13, and dwp 2.42 crashes on it: no package of that pair
    [ $cc-$v = gcc-5 ] || llvm-dwp -e $n-split.so -o $n-split.dwp

    # type units (.debug_types in DWARF 4, DW_UT_type units in .debug_info in DWARF 5)
    $CC -gdwarf-$v -fdebug-types-section -fPIC -c shapes.c -o $n-types-shapes.o
    $CC -gdwarf-$v -fdebug-types-section $SO $LD -Wl,--build-id=sha1 -o $n-types.so shapes.c shapes_other.c
  done
done

# the oldest DWARF that GCC still writes, which places a member by an expression, and the 64-bit form of DWARF
$GCC -gdwarf-2 $SO -Wl,--build-id=sha1 -o $E/gcc-dw2.so shapes.c shapes_other.c
$GCC -gdwarf-4 -gdwarf64 -fPIC -c shapes.c -o $E/gcc-dw4-64-shapes.o
$GCC -gdwarf-5 -gdwarf64 $SO -Wl,--build-id=sha1 -o $E/gcc-dw5-64.so shapes.c shapes_other.c

# compressed debug sections: SHF_COMPRESSED zlib and zstd, and the old .zdebug_* of GNU
for z in zlib zstd; do
  $GCC -gdwarf-5 -gz=$z -fPIC -c shapes.c -o $E/gcc-dw5-gz-$z-shapes.o
  $GCC -gdwarf-5 -gz=$z $SO -Wl,--build-id=sha1 -Wl,--compress-debug-sections=$z -o $E/gcc-dw5-gz-$z.so shapes.c shapes_other.c
done
# (gcc 13 ignores -gz=zlib-gnu; objcopy makes the sections)
objcopy --compress-debug-sections=zlib-gnu $E/gcc-dw4-shapes.o $E/gcc-dw4-zdebug-shapes.o

# a thread-local variable in an archive beside a member without one. gcc and clang say its place on x86_64 by DTPOFF32 and
# DTPOFF64. clang 18 says none on aarch64, so the assembly of its object is given the relocation by which a newer one does,
# in the bytes that pad the unit's end.
for cc in gcc clang; do
  if [ $cc = gcc ]; then CC="$GCC"; else CC="$CLANG"; fi
  $CC -gdwarf-5 -fPIC -c tls.c -o $E/$cc-tls.o
  llvm-ar rcsD $E/$cc-tls.a $E/$cc-tls.o $E/$cc-dw5-other.o
done
AT="clang -Qunused-arguments $C -ffile-compilation-dir=. --target=aarch64-linux-gnu -gdwarf-5 -fPIC"
$AT -S tls.c -o $A/clang-tls.s
sed 's/^\.Ldebug_info_end0:/\t.reloc ., R_AARCH64_TLS_DTPREL64, record+1\n\t.xword 0\n&/' $A/clang-tls.s > $A/clang-tls-located.s
$AT -c $A/clang-tls-located.s -o $A/clang-tls.o
$AT -c shapes_other.c -o $A/clang-tls-other.o
llvm-ar rcsD $A/clang-tls.a $A/clang-tls.o $A/clang-tls-other.o

# a library with a unit that has no debug information beside one that has it
$CLANG -fPIC -c partly.c -o $E/partly.o
$CLANG -gdwarf-5 $SO -fuse-ld=lld -Wl,--build-id=sha1 -o $E/clang-partly.so shapes_other.c $E/partly.o
rm $E/partly.o

# stripped library, its debug file, joined by build id and .gnu_debuglink
$GCC -gdwarf-5 $SO -Wl,--build-id=sha1 -o $E/stripped.so shapes.c shapes_other.c
objcopy --only-keep-debug $E/stripped.so $E/stripped.so.debug
objcopy --strip-all $E/stripped.so
(cd $E && objcopy --add-gnu-debuglink=stripped.so.debug stripped.so)

# ---- a supplementary file of dwz: the entries that two libraries share are moved to it, which each names by
# .gnu_debugaltlink in DWARF 4 and by .debug_sup in DWARF 5. dwz writes DW_FORM_GNU_ref_alt, GNU_strp_alt, ref_sup4 and
# strp_sup; sup8.S writes ref_sup8, which dwz writes only past 4 GiB.
# The checksum that dwz -5 gives its supplementary file differs at each run.
for v in 4 5; do
  [ $v = 4 ] && DWZ=dwz || DWZ="dwz -5"
  $GCC -gdwarf-$v $SO -Wl,--build-id=sha1 -o $E/dwz$v.so shapes.c shapes_other.c
  $GCC -gdwarf-$v $SO -Wl,--build-id=sha1 -o $E/dwz$v-second.so shapes.c
  (cd $E && $DWZ -m dwz$v.sup -M dwz$v.sup dwz$v.so dwz$v-second.so)
  rm $E/dwz$v-second.so
done
SUP8="clang -Qunused-arguments --target=x86_64-linux-gnu -c sup8.S"
$SUP8 -o $E/sup8.o
$SUP8 -DSUPPLEMENT -o $E/sup8.sup

# functions by another name than their own, in a library that has its debug information and in one whose debug file has it. ld.lld makes
# one of two functions of the same code.
$CLANG -gdwarf-5 $SO -fuse-ld=lld -ffunction-sections -Wl,--icf=all -Wl,--version-script=alias.map -Wl,--build-id=sha1 -o $E/alias.so alias.c alias_other.c
objcopy --only-keep-debug $E/alias.so $E/alias-stripped.so.debug
objcopy --strip-all $E/alias.so $E/alias-stripped.so
(cd $E && objcopy --add-gnu-debuglink=alias-stripped.so.debug alias-stripped.so)

# ---- entries of functions that state no types: GCC at -g1, whose flags its producer records or not, and an assembler's
gcc $C -g1 -fdebug-prefix-map=$PWD=. $SO -Wl,--build-id=sha1 -o $E/gcc-g1.so untyped.c
$GCC -g1 -O2 -gno-record-gcc-switches $SO -Wl,--build-id=sha1 -o $E/gcc-g1-o2.so untyped.c
gcc $C -g -fdebug-prefix-map=$PWD=. $SO -Wl,--build-id=sha1 -o $E/gas.so handwritten.S shapes_other.c

# functions of nothing, each alone in its unit, which state their types by saying nothing: GCC's and Clang's, of C with
# and without a prototype and of C++
for cc in gcc clang; do
  if [ $cc = gcc ]; then CC="gcc $C -fdebug-prefix-map=$PWD=."; CXX="g++ -O0 -ffreestanding -fno-exceptions -fdebug-prefix-map=$PWD=."; LD=""
  else CC="$CLANG"; CXX="clang++ -Qunused-arguments -O0 -ffreestanding -fno-exceptions -ffile-compilation-dir=."; LD="-fuse-ld=lld"; fi
  $CC -g -fPIC -DNAME=${cc}_proto -c voids.c -o $E/$cc-void-proto.o
  $CC -g -fPIC -DKNR -DNAME=${cc}_knr -c voids.c -o $E/$cc-void-knr.o
  $CXX -g -fPIC -DNAME=${cc}_cpp -x c++ -c voids.c -o $E/$cc-void-cpp.o
  ${CC%% *} $SO $LD -Wl,--build-id=sha1 -o $E/$cc-voids.so $E/$cc-void-proto.o $E/$cc-void-knr.o $E/$cc-void-cpp.o
  rm $E/$cc-void-proto.o $E/$cc-void-knr.o $E/$cc-void-cpp.o
done
# C++ of GCC's with no flag -g alone: a later -g over -g1, and -gdwarf-4, which ask for types
GXX="g++ -O0 -ffreestanding -fno-exceptions -fdebug-prefix-map=$PWD=."
$GXX -g1 -g -fPIC -DNAME=late -x c++ -c voids.c -o $E/gcc-void-late.o
$GXX -gdwarf-4 -fPIC -DNAME=dwarf4 -x c++ -c voids.c -o $E/gcc-void-dwarf4.o
g++ $SO -Wl,--build-id=sha1 -o $E/gcc-voids-cpp.so $E/gcc-void-late.o $E/gcc-void-dwarf4.o
rm $E/gcc-void-late.o $E/gcc-void-dwarf4.o
# a record of one header at the line of another header of the same name, and one with unnamed members, which one unit only
# declares: the unit of the header that is read is built without -g
for f in declares other; do gcc $C -fdebug-prefix-map=$PWD=. -g -fPIC -c samename/$f.c -o $E/samename-$f.o; done
gcc $C -fPIC -c samename/built_plain.c -o $E/samename-plain.o
gcc $SO -Wl,--build-id=sha1 -o $E/gcc-samename.so $E/samename-declares.o $E/samename-other.o $E/samename-plain.o
rm $E/samename-declares.o $E/samename-other.o $E/samename-plain.o
# types that one unit of C++ writes whole and another only names, some broken across units, beside a unit of C
for cc in gcc clang; do
  if [ $cc = gcc ]; then CC="gcc $C -fdebug-prefix-map=$PWD=."; CXX="g++ -O0 -ffreestanding -fno-exceptions -fdebug-prefix-map=$PWD=."; LD=""
  else CC="$CLANG"; CXX="clang++ -Qunused-arguments -O0 -ffreestanding -fno-exceptions -ffile-compilation-dir=."; LD="-fuse-ld=lld"; fi
  for f in odr_whole odr_named odr_broken; do $CXX -g -fPIC -c $f.cpp -o $E/$cc-$f.o; done
  $CC -g -fPIC -c odr_c.c -o $E/$cc-odr_c.o
  ${CC%% *} $SO $LD -Wl,--build-id=sha1 -o $E/$cc-odr.so $E/$cc-odr_whole.o $E/$cc-odr_named.o $E/$cc-odr_broken.o $E/$cc-odr_c.o
  rm $E/$cc-odr_whole.o $E/$cc-odr_named.o $E/$cc-odr_broken.o $E/$cc-odr_c.o
done

# ---- forms that no reader models, beside a record that each does
$GCC -g -fPIC -c vla.c -o $E/gcc-vla.o
for cc in g++ clang++; do
  if [ $cc = g++ ]; then CXX="g++ -O0 -ffreestanding -fno-exceptions -gno-record-gcc-switches -fdebug-prefix-map=$PWD=."; n=gcc; LD=""
  else CXX="clang++ -Qunused-arguments -O0 -ffreestanding -fno-exceptions -ffile-compilation-dir=. -fstandalone-debug"; n=clang; LD="-fuse-ld=lld"; fi
  $CXX -g $SO $LD -Wl,--build-id=sha1 -o $E/$n-odd.so odd.cpp
  $CXX -g $SO $LD -Wl,--build-id=sha1 -o $E/$n-enums.so enums.cpp
done

# ---- declarations that only the function's own unit completes: a record that another unit without debug information
# defines, records of one name in the scopes of C++, and the units of a link that compiles them at the link
for cc in gcc clang; do
  if [ $cc = gcc ]; then CC="$GCC"; CXX="g++ -O0 -ffreestanding -fno-exceptions -gno-record-gcc-switches -fdebug-prefix-map=$PWD=."; LD=""
  else CC="$CLANG"; CXX="clang++ -Qunused-arguments -O0 -ffreestanding -fno-exceptions -ffile-compilation-dir=."; LD="-fuse-ld=lld"; fi
  $CC -g -fPIC -c opaque_user.c -o $E/$cc-opaque-user.o
  $CC -fPIC -c opaque_definer.c -o $E/$cc-opaque-definer.o
  $CC -g -fPIC -c opaque_other.c -o $E/$cc-opaque-other.o
  ${CC%% *} $SO $LD -Wl,--build-id=sha1 -o $E/$cc-opaque.so $E/$cc-opaque-user.o $E/$cc-opaque-definer.o $E/$cc-opaque-other.o
  rm $E/$cc-opaque-user.o $E/$cc-opaque-definer.o $E/$cc-opaque-other.o
  $CXX -g $SO $LD -Wl,--build-id=sha1 -o $E/$cc-scopes.so scopes.cpp
  $CC -g $SO $LD -Wl,--version-script=versions.map -Wl,--build-id=sha1 -o $E/$cc-versions.so versions.c
done
for v in 4 5; do gcc $C -fdebug-prefix-map=$PWD=. -gdwarf-$v -gstrict-dwarf $SO -Wl,--build-id=sha1 -o $E/gcc-strict$v.so aligned.c; done
gcc $C -fdebug-prefix-map=$PWD=. -gdwarf-4 -gstrict-dwarf $SO -Wl,--build-id=sha1 -o $E/gcc-strict4-halves.so halves.c
$GCC -g -flto -flto-partition=none $SO -Wl,--build-id=sha1 -o $E/gcc-lto.so shapes.c shapes_other.c

# ---- ELF aarch64 (clang and ld.lld; no aarch64 gcc here)
AC="$CLANG --target=aarch64-linux-gnu -gdwarf-5"
$AC -fPIC -c shapes.c -o $A/clang-dw5-shapes.o
$AC -fPIC -c shapes_other.c -o $A/clang-dw5-other.o
$AC $SO -fuse-ld=lld -Wl,--build-id=sha1 -o $A/clang-dw5.so shapes.c shapes_other.c

# ---- Mach-O arm64: objects, static library, dylib with a debug map, dSYM
M=out/macho
MC="$CLANG --target=arm64-apple-macos13"
for v in 4 5; do
  $MC -gdwarf-$v -c shapes.c -o $M/dw$v-shapes.o
  $MC -gdwarf-$v -c shapes_other.c -o $M/dw$v-other.o
  llvm-ar --format=darwin rcsD $M/dw$v.a $M/dw$v-shapes.o $M/dw$v-other.o
  ld64.lld-18 -dylib -arch arm64 -platform_version macos 13.0 13.0 -oso_prefix . \
    -install_name @rpath/dw$v.dylib -o $M/dw$v.dylib $M/dw$v-shapes.o $M/dw$v-other.o
  dsymutil --oso-prepend-path=. $M/dw$v.dylib -o $M/dw$v.dylib.dSYM
done
# a debug map whose objects are members of an archive: N_OSO is "archive(member)"
ld64.lld-18 -dylib -arch arm64 -platform_version macos 13.0 13.0 -oso_prefix . -all_load \
  -install_name @rpath/from-a.dylib -o $M/from-a.dylib $M/dw4.a

# a universal archive and the DWARF file of a universal dSYM, of arm64 and x86_64, and an object whose names in the debug
# information are not those that C asks for
MX="$CLANG --target=x86_64-apple-macos13 -gdwarf-5"
$MX -c shapes.c -o $M/x64-shapes.o
$MX -c shapes_other.c -o $M/x64-other.o
llvm-ar --format=darwin rcsD $M/x64.a $M/x64-shapes.o $M/x64-other.o
llvm-lipo-18 -create $M/x64.a $M/dw5.a -output $M/universal.a
ld64.lld-18 -dylib -arch x86_64 -platform_version macos 13.0 13.0 -oso_prefix . \
  -install_name @rpath/x64.dylib -o $M/x64.dylib $M/x64-shapes.o $M/x64-other.o
dsymutil --oso-prepend-path=. $M/x64.dylib -o $M/x64.dylib.dSYM
llvm-lipo-18 -create $M/x64.dylib.dSYM/Contents/Resources/DWARF/x64.dylib $M/dw5.dylib.dSYM/Contents/Resources/DWARF/dw5.dylib \
  -output $M/universal-dsym
clang -Qunused-arguments -O0 -ffreestanding -ffile-compilation-dir=. --target=arm64-apple-macos13 -gdwarf-5 -c names.cpp -o $M/names.o

# ---- COFF x86_64: CodeView objects, static library, DLL and PDB
W=out/coff
WC="$CLANG --target=x86_64-pc-windows-msvc -gcodeview -g -mno-incremental-linker-compatible"
$WC -c shapes.c -o $W/shapes.obj
$WC -c shapes_other.c -o $W/shapes_other.obj
$WC -c big.c -o $W/big.obj
llvm-lib /OUT:$W/shapes.lib $W/shapes.obj $W/shapes_other.obj
$WC -c flat.c -o $W/flat.obj
llvm-lib /OUT:$W/flat.lib $W/flat.obj
LINK="lld-link /DLL /NOENTRY /NODEFAULTLIB /Brepro /NOIMPLIB /DEBUG /PDBALTPATH:%_PDB% /PDBSOURCEPATH:C:\\fixtures"
$LINK /OUT:$W/shapes.dll /PDB:$W/shapes.pdb $W/shapes.obj $W/shapes_other.obj
# the PDB of another build, for a mismatched GUID
mkdir $W/other-build
$LINK /OUT:$W/other-build/shapes.dll /PDB:$W/other-build/shapes.pdb $W/shapes.obj

# an enum that is declared alone, without and with a width
$WC -c fwd.c -o $W/fwd.obj
clang++ -Qunused-arguments -O0 -ffreestanding -ffile-compilation-dir=. --target=x86_64-pc-windows-msvc -gcodeview -g -mno-incremental-linker-compatible -c kind.cpp -o $W/kind.obj
clang++ -Qunused-arguments -O0 -ffreestanding -ffile-compilation-dir=. --target=x86_64-pc-windows-msvc -gcodeview -g -mno-incremental-linker-compatible -c enums.cpp -o $W/enums.obj
clang++ -Qunused-arguments -O0 -ffreestanding -ffile-compilation-dir=. --target=x86_64-pc-windows-msvc -gcodeview -g -mno-incremental-linker-compatible -c overload.cpp -o $W/overload.obj

# a record that only the function's unit declares, in objects and in a PDB
for f in opaque_user opaque_other; do $WC -c $f.c -o $W/$f.obj; done
clang -Qunused-arguments $C -ffile-compilation-dir=. --target=x86_64-pc-windows-msvc -c opaque_definer.c -o $W/opaque_definer.obj
llvm-lib /OUT:$W/opaque.lib $W/opaque_user.obj $W/opaque_definer.obj $W/opaque_other.obj
$LINK /OUT:$W/opaque.dll /PDB:$W/opaque.pdb $W/opaque_user.obj $W/opaque_definer.obj $W/opaque_other.obj
rm $W/opaque_user.obj $W/opaque_definer.obj $W/opaque_other.obj

# the types of odr.h in CodeView, in objects and in a PDB
for f in odr_whole odr_named odr_broken; do clang++ -Qunused-arguments -O0 -ffreestanding -fno-exceptions -ffile-compilation-dir=. --target=x86_64-pc-windows-msvc -gcodeview -g -mno-incremental-linker-compatible -c $f.cpp -o $W/$f.obj; done
$WC -c odr_c.c -o $W/odr_c.obj
llvm-lib /OUT:$W/odr.lib $W/odr_whole.obj $W/odr_named.obj $W/odr_broken.obj $W/odr_c.obj
# the PDB holds the units of C++ alone, since it says of no type whether one of them or of C wrote it
$LINK /OUT:$W/odr.dll /PDB:$W/odr.pdb $W/odr_whole.obj $W/odr_named.obj $W/odr_broken.obj
rm $W/odr_whole.obj $W/odr_named.obj $W/odr_broken.obj $W/odr_c.obj

# the same units in objects of CodeView, in which Clang writes the fields of an unnamed member as the record's own
for f in declares other; do $WC -c samename/$f.c -o $W/samename-$f.obj; done
llvm-lib /OUT:$W/samename.lib $W/samename-declares.obj $W/samename-other.obj
rm $W/samename-declares.obj $W/samename-other.obj

# records of headers.h, a header that gives no code: lld's modules list their .c file alone. msvc/x64/headers are of the same
# sources, by cl and link with the switches that msvc/x64/log.txt has for shapes.c, and the link takes
# /ALTERNATENAME:_fltused=use_header_pair besides, since headers_b.c uses a double and no library is linked.
mkdir -p $W/headers
for f in headers_a headers_b; do $WC -c $f.c -o $W/headers/$f.obj; done
$LINK /ALTERNATENAME:_fltused=use_header_pair /OUT:$W/headers/headers.dll /PDB:$W/headers/headers.pdb $W/headers/headers_a.obj $W/headers/headers_b.obj
rm $W/headers/headers_a.obj $W/headers/headers_b.obj

# DWARF in COFF, as GCC and Clang write it for the GNU system on Windows: an object, and a DLL whose symbol table lld leaves out
WG="$CLANG --target=x86_64-w64-windows-gnu -gdwarf-5 -mno-incremental-linker-compatible"
$WG -c shapes_other.c -o $W/dwarf.obj
lld-link /lldmingw /DLL /NOENTRY /NODEFAULTLIB /Brepro /NOIMPLIB /DEBUG:DWARF /OUT:$W/dwarf.dll $W/dwarf.obj

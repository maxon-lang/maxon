// Probe of Windows NT file calls. Run on x64 Windows: go run main.go
// It works only inside a fresh temporary directory, which it removes at the end.
package main

import (
	"bufio"
	"fmt"
	"io"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"sort"
	"strings"
	"syscall"
	"time"
	"unicode/utf16"
	"unsafe"
)

var (
	ntdll    = syscall.NewLazyDLL("ntdll.dll")
	kernel32 = syscall.NewLazyDLL("kernel32.dll")
	advapi32 = syscall.NewLazyDLL("advapi32.dll")

	pNtCreateFile         = ntdll.NewProc("NtCreateFile")
	pNtSetInformationFile = ntdll.NewProc("NtSetInformationFile")
	pNtFsControlFile      = ntdll.NewProc("NtFsControlFile")
	pRtlGetVersion        = ntdll.NewProc("RtlGetVersion")
	pRtlAcquirePrivilege  = ntdll.NewProc("RtlAcquirePrivilege")
	pRtlReleasePrivilege  = ntdll.NewProc("RtlReleasePrivilege")

	pGetFileInformationByHandleEx  = kernel32.NewProc("GetFileInformationByHandleEx")
	pGetVolumeInformationByHandleW = kernel32.NewProc("GetVolumeInformationByHandleW")
	pCreateSymbolicLinkW           = kernel32.NewProc("CreateSymbolicLinkW")
	pOpenProcessToken              = advapi32.NewProc("OpenProcessToken")
	pGetTokenInformation           = advapi32.NewProc("GetTokenInformation")
)

const (
	synchronize         = 0x00100000
	deleteAccess        = 0x00010000
	readControl         = 0x00020000
	fileReadData        = 0x0001 // FILE_LIST_DIRECTORY
	fileWriteData       = 0x0002 // FILE_ADD_FILE
	fileAppendData      = 0x0004 // FILE_ADD_SUBDIRECTORY
	fileTraverse        = 0x0020
	fileReadAttributes  = 0x0080
	fileWriteAttributes = 0x0100

	dirAccess  = readControl | fileReadData | fileWriteData | fileAppendData | fileTraverse | fileReadAttributes | synchronize
	fileAccess = readControl | fileReadData | fileWriteData | fileAppendData | fileReadAttributes | fileWriteAttributes | synchronize
	delAccess  = deleteAccess | fileReadAttributes | synchronize
	attrAccess = fileReadAttributes | synchronize

	shareAll = 7

	fileOpen   = 1
	fileCreate = 2

	optDirectory    = 0x00000001
	optSyncNonalert = 0x00000020
	optNonDirectory = 0x00000040
	optBackupIntent = 0x00004000
	optReparsePoint = 0x00200000

	objCaseInsensitive = 0x00000040
	objDontReparse     = 0x00001000

	attrReadonly = 0x01
	attrNormal   = 0x80

	fsctlSetReparsePoint = 0x000900A4
	tagMountPoint        = 0xA0000003
	tagSymlink           = 0xA000000C

	classRename        = 10
	classDisposition   = 13
	classDispositionEx = 64
	classRenameEx      = 65

	seSymlinkPrivilege = 35
)

type unicodeString struct {
	Length        uint16
	MaximumLength uint16
	Buffer        *uint16
}

type objectAttributes struct {
	Length             uint32
	RootDirectory      syscall.Handle
	ObjectName         *unicodeString
	Attributes         uint32
	SecurityDescriptor uintptr
	SecurityQoS        uintptr
}

type ioStatusBlock struct {
	Status      uintptr
	Information uintptr
}

type renameInformation struct {
	Flags          uint32 // class 10: the low byte is ReplaceIfExists
	RootDirectory  syscall.Handle
	FileNameLength uint32
	FileName       [syscall.MAX_PATH]uint16
}

// status is an NTSTATUS.
type status uint32

func (s status) String() string {
	if s == 0 {
		return "OK"
	}
	return fmt.Sprintf("0x%08X", uint32(s))
}

// dir is a held directory handle and the path it was opened at.
type dir struct {
	h    syscall.Handle
	path string
}

func (d dir) join(name string) string { return d.path + `\` + name }

var root, dst dir

var seq int

func uniq(prefix string) string {
	seq++
	return fmt.Sprintf("%s%03d", prefix, seq)
}

func line(id, what string, result any, facts ...string) {
	s := fmt.Sprintf("%s %s: %v", id, what, result)
	for _, f := range facts {
		if f != "" {
			s += " " + f
		}
	}
	fmt.Println(s)
}

func guard(id, what string, f func()) {
	defer func() {
		if r := recover(); r != nil {
			line(id, what, "PANIC", fmt.Sprint(r))
		}
	}()
	f()
}

func ntCreate(parent syscall.Handle, name string, access, objFlags, fileAttrs, disposition, options uint32) (syscall.Handle, status) {
	u := utf16.Encode([]rune(name))
	n := len(u)
	u = append(u, 0)
	us := &unicodeString{Length: uint16(n * 2), MaximumLength: uint16(n*2 + 2), Buffer: &u[0]}
	oa := &objectAttributes{RootDirectory: parent, ObjectName: us, Attributes: objFlags | objCaseInsensitive}
	oa.Length = uint32(unsafe.Sizeof(*oa))
	iosb := &ioStatusBlock{}
	var h syscall.Handle
	r, _, _ := pNtCreateFile.Call(
		uintptr(unsafe.Pointer(&h)), uintptr(access), uintptr(unsafe.Pointer(oa)), uintptr(unsafe.Pointer(iosb)),
		0, uintptr(fileAttrs), shareAll, uintptr(disposition), uintptr(options|optSyncNonalert), 0, 0)
	runtime.KeepAlive(u)
	if status(r) >= 0x80000000 {
		return syscall.InvalidHandle, status(r)
	}
	return h, status(r)
}

func closeH(h syscall.Handle) {
	if h != syscall.InvalidHandle && h != 0 {
		syscall.CloseHandle(h)
	}
}

func openObj(parent dir, name string, access uint32) (syscall.Handle, status) {
	return ntCreate(parent.h, name, access, 0, 0, fileOpen, optReparsePoint|optBackupIntent)
}

func setInfo(h syscall.Handle, p unsafe.Pointer, size uintptr, class uint32) status {
	iosb := &ioStatusBlock{}
	r, _, _ := pNtSetInformationFile.Call(uintptr(h), uintptr(unsafe.Pointer(iosb)), uintptr(p), size, uintptr(class))
	return status(r)
}

func tagInfo(h syscall.Handle) string {
	var info struct{ Attributes, Tag uint32 }
	r, _, e := pGetFileInformationByHandleEx.Call(uintptr(h), 9, uintptr(unsafe.Pointer(&info)), unsafe.Sizeof(info))
	if r == 0 {
		return "taginfo-failed(" + winErr(e) + ")"
	}
	return fmt.Sprintf("attrs=0x%X tag=0x%X", info.Attributes, info.Tag)
}

// look describes what a name is now, without following it.
func look(parent dir, name string) string {
	h, st := openObj(parent, name, attrAccess)
	if h == syscall.InvalidHandle {
		return "absent(" + st.String() + ")"
	}
	defer closeH(h)
	return "[" + tagInfo(h) + "]"
}

func winErr(e error) string {
	if n, ok := e.(syscall.Errno); ok {
		return fmt.Sprintf("win32:%d %q", uint32(n), n.Error())
	}
	return fmt.Sprintf("%q", fmt.Sprint(e))
}

// ---- setup helpers; a failed setup step is reported on its own line.

func setupFail(what string, st status) {
	line("SETUP", what, st)
}

func mkFileAttr(parent dir, name, content string, fileAttrs uint32) {
	h, st := ntCreate(parent.h, name, fileAccess, 0, fileAttrs, fileCreate, optNonDirectory)
	if h == syscall.InvalidHandle {
		setupFail("create file "+name, st)
		return
	}
	if content != "" {
		if _, err := syscall.Write(h, []byte(content)); err != nil {
			line("SETUP", "write "+name, winErr(err))
		}
	}
	closeH(h)
}

func mkFile(parent dir, name string) { mkFileAttr(parent, name, "data", attrNormal) }

func mkDirHeld(parent dir, name string) dir {
	h, st := ntCreate(parent.h, name, dirAccess, 0, attrNormal, fileCreate, optDirectory|optBackupIntent)
	if h == syscall.InvalidHandle {
		setupFail("create directory "+name, st)
	}
	return dir{h, parent.join(name)}
}

func mkDir(parent dir, name string) { closeH(mkDirHeld(parent, name).h) }

func mkDirWithFile(parent dir, name string) {
	d := mkDirHeld(parent, name)
	if d.h != syscall.InvalidHandle {
		mkFile(d, "inner")
		closeH(d.h)
	}
}

func reparseBuffer(tag uint32, substitute, print string, relative bool) []byte {
	s := utf16.Encode([]rune(substitute))
	p := utf16.Encode([]rune(print))
	var path []uint16
	path = append(path, s...)
	path = append(path, 0)
	path = append(path, p...)
	path = append(path, 0)
	header := 8
	if tag == tagSymlink {
		header = 12
	}
	b := make([]byte, 8+header+2*len(path))
	put16 := func(o int, v int) { b[o], b[o+1] = byte(v), byte(v>>8) }
	put32 := func(o int, v uint32) { put16(o, int(v&0xffff)); put16(o+2, int(v>>16)) }
	put32(0, tag)
	put16(4, header+2*len(path))
	put16(8, 0)
	put16(10, 2*len(s))
	put16(12, 2*len(s)+2)
	put16(14, 2*len(p))
	if tag == tagSymlink && relative {
		put32(16, 1)
	}
	for i, c := range path {
		put16(8+header+2*i, int(c))
	}
	return b
}

// setReparse creates name (FILE_CREATE) and sets the reparse data on it.
// On failure the placeholder is deleted again.
func setReparse(parent dir, name string, isDir bool, buf []byte) (status, string) {
	opts := uint32(optReparsePoint | optBackupIntent)
	if isDir {
		opts |= optDirectory
	} else {
		opts |= optNonDirectory
	}
	h, st := ntCreate(parent.h, name, fileAccess|deleteAccess, 0, attrNormal, fileCreate, opts)
	if h == syscall.InvalidHandle {
		return st, "at=create"
	}
	defer closeH(h)
	iosb := &ioStatusBlock{}
	r, _, _ := pNtFsControlFile.Call(uintptr(h), 0, 0, 0, uintptr(unsafe.Pointer(iosb)), fsctlSetReparsePoint,
		uintptr(unsafe.Pointer(&buf[0])), uintptr(len(buf)), 0, 0)
	if r != 0 {
		disp := uint32(1)
		setInfo(h, unsafe.Pointer(&disp), 1, classDisposition)
		return status(r), "at=fsctl"
	}
	return 0, ""
}

func isAbs(target string) bool { return len(target) > 2 && target[1] == ':' }

func symlinkPlain(parent dir, name string, isDir bool, target string) (status, string) {
	sub := target
	if isAbs(target) {
		sub = `\??\` + target
	}
	return setReparse(parent, name, isDir, reparseBuffer(tagSymlink, sub, target, !isAbs(target)))
}

// symlinkPriv is symlinkPlain inside RtlAcquirePrivilege.
func symlinkPriv(parent dir, name string, isDir bool, target string) (acq, st status, at string) {
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	priv := uint32(seSymlinkPrivilege)
	var state uintptr
	r, _, _ := pRtlAcquirePrivilege.Call(uintptr(unsafe.Pointer(&priv)), 1, 0, uintptr(unsafe.Pointer(&state)))
	acq = status(r)
	if acq == 0 {
		defer pRtlReleasePrivilege.Call(state)
	}
	st, at = symlinkPlain(parent, name, isDir, target)
	return
}

func symlinkWin32(linkPath string, isDir bool, target string) error {
	l, err := syscall.UTF16PtrFromString(linkPath)
	if err != nil {
		return err
	}
	t, err := syscall.UTF16PtrFromString(target)
	if err != nil {
		return err
	}
	flags := uintptr(0x2)
	if isDir {
		flags |= 0x1
	}
	r, _, e := pCreateSymbolicLinkW.Call(uintptr(unsafe.Pointer(l)), uintptr(unsafe.Pointer(t)), flags)
	if r&0xff == 0 {
		return e
	}
	return nil
}

var symMethod string // "", "plain", "privilege" or "win32"

func chooseSymMethod() {
	mkFile(root, "m-target")
	if st, _ := symlinkPlain(root, "m-plain", false, "m-target"); st == 0 {
		symMethod = "plain"
	} else if _, st, _ := symlinkPriv(root, "m-priv", false, "m-target"); st == 0 {
		symMethod = "privilege"
	} else if symlinkWin32(root.join("m-win32"), false, "m-target") == nil {
		symMethod = "win32"
	}
	if symMethod == "" {
		line("INFO", "symlink method for P1,P3,P5", "NONE", "symlink cases are skipped, junctions only; dangling link is a dangling junction")
	} else {
		line("INFO", "symlink method for P1,P3,P5", "OK", "method="+symMethod)
	}
}

// mkSymlink makes a relative symlink by the chosen method; false means it could not.
func mkSymlink(parent dir, name string, isDir bool, target string) bool {
	var st status
	switch symMethod {
	case "plain":
		st, _ = symlinkPlain(parent, name, isDir, target)
	case "privilege":
		_, st, _ = symlinkPriv(parent, name, isDir, target)
	case "win32":
		if err := symlinkWin32(parent.join(name), isDir, target); err != nil {
			line("SETUP", "symlink "+name, winErr(err))
			return false
		}
		return true
	default:
		return false
	}
	if st != 0 {
		setupFail("symlink "+name, st)
		return false
	}
	return true
}

func mkJunction(parent dir, name, absTarget string) bool {
	st, at := setReparse(parent, name, true, reparseBuffer(tagMountPoint, `\??\`+absTarget, absTarget, false))
	if st != 0 {
		line("SETUP", "junction "+name, st, at)
	}
	return st == 0
}

// ---- header

func header(tmp string) {
	var v struct {
		Size, Major, Minor, Build, Platform uint32
		CSD                                 [128]uint16
	}
	v.Size = uint32(unsafe.Sizeof(v))
	pRtlGetVersion.Call(uintptr(unsafe.Pointer(&v)))

	elevated, priv := "unknown", "unknown"
	var tok syscall.Handle
	cur, _ := syscall.GetCurrentProcess()
	if r, _, e := pOpenProcessToken.Call(uintptr(cur), 0x8, uintptr(unsafe.Pointer(&tok))); r != 0 {
		var el, n uint32
		if r, _, _ := pGetTokenInformation.Call(uintptr(tok), 20, uintptr(unsafe.Pointer(&el)), 4, uintptr(unsafe.Pointer(&n))); r != 0 {
			elevated = fmt.Sprint(el != 0)
		}
		buf := make([]uint32, 1024)
		if r, _, _ := pGetTokenInformation.Call(uintptr(tok), 3, uintptr(unsafe.Pointer(&buf[0])), uintptr(len(buf)*4), uintptr(unsafe.Pointer(&n))); r != 0 {
			priv = "absent"
			for i := 0; i < int(buf[0]) && 3+3*i < len(buf); i++ {
				if buf[1+3*i] == seSymlinkPrivilege && buf[2+3*i] == 0 {
					priv = fmt.Sprintf("present,enabled=%v", buf[3+3*i]&2 != 0)
				}
			}
		}
		closeH(tok)
	} else {
		elevated = winErr(e)
	}

	devmode := "not set"
	var key syscall.Handle
	sub, _ := syscall.UTF16PtrFromString(`SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock`)
	val, _ := syscall.UTF16PtrFromString("AllowDevelopmentWithoutDevLicense")
	if err := syscall.RegOpenKeyEx(syscall.HKEY_LOCAL_MACHINE, sub, 0, syscall.KEY_READ|0x100, &key); err == nil {
		var typ, data, size uint32 = 0, 0, 4
		if err := syscall.RegQueryValueEx(key, val, nil, &typ, (*byte)(unsafe.Pointer(&data)), &size); err == nil {
			devmode = fmt.Sprint(data)
		}
		syscall.RegCloseKey(key)
	}

	fsName := make([]uint16, 64)
	fsys := ""
	if r, _, e := pGetVolumeInformationByHandleW.Call(uintptr(root.h), 0, 0, 0, 0, 0, uintptr(unsafe.Pointer(&fsName[0])), uintptr(len(fsName))); r != 0 {
		fsys = syscall.UTF16ToString(fsName)
	} else {
		fsys = winErr(e)
	}
	fmt.Printf("Windows %d.%d build %d; elevated=%s; SeCreateSymbolicLinkPrivilege=%s; developerMode=%s; fs=%s; go=%s %s; temp=%s\n",
		v.Major, v.Minor, v.Build, elevated, priv, devmode, fsys, runtime.Version(), runtime.GOARCH, tmp)
	fmt.Println("INFO every NtCreateFile uses share read|write|delete, OBJ_CASE_INSENSITIVE and FILE_SYNCHRONOUS_IO_NONALERT; opens of existing objects add FILE_OPEN_FOR_BACKUP_INTENT")
}

// ---- P1

func p1() {
	mkFile(root, "p1file")
	mkDirWithFile(root, "p1dir")
	type item struct{ kind, name string }
	items := []item{{"file", "p1file"}, {"directory", "p1dir"}}
	if mkSymlink(root, "p1fsl", false, "p1file") {
		items = append(items, item{"file-symlink", "p1fsl"})
	}
	if mkSymlink(root, "p1dsl", true, "p1dir") {
		items = append(items, item{"dir-symlink", "p1dsl"})
	}
	if mkJunction(root, "p1junc", root.join("p1dir")) {
		items = append(items, item{"junction", "p1junc"})
	}
	if mkSymlink(root, "p1dang", false, "p1nowhere") {
		items = append(items, item{"dangling-symlink", "p1dang"})
	} else if mkJunction(root, "p1dang", root.join("p1nowhere")) {
		items = append(items, item{"dangling-junction", "p1dang"})
	}
	items = append(items, item{"missing", "p1missing"})

	ways := []struct {
		id, name string
		obj, opt uint32
	}{
		{"P1a", "DONT_REPARSE", objDontReparse, 0},
		{"P1b", "DONT_REPARSE+OPEN_REPARSE_POINT", objDontReparse, optReparsePoint},
		{"P1c", "OPEN_REPARSE_POINT", 0, optReparsePoint},
	}
	kinds := []struct {
		name string
		opt  uint32
	}{{"any", 0}, {"DIRECTORY_FILE", optDirectory}, {"NON_DIRECTORY_FILE", optNonDirectory}}
	for _, w := range ways {
		for _, it := range items {
			for _, k := range kinds {
				what := it.kind + " " + w.name + " " + k.name
				guard(w.id, what, func() {
					h, st := ntCreate(root.h, it.name, attrAccess, w.obj, 0, fileOpen, w.opt|k.opt|optBackupIntent)
					facts := ""
					if h != syscall.InvalidHandle {
						facts = tagInfo(h)
						closeH(h)
					}
					line(w.id, what, st, facts)
				})
			}
		}
	}
}

// ---- P2

func followFacts(linkPath, targetPath string) string {
	var out []string
	if t, err := os.Readlink(linkPath); err != nil {
		out = append(out, "readlink-err="+fmt.Sprintf("%q", err.Error()))
	} else {
		out = append(out, "readlink="+fmt.Sprintf("%q", t))
	}
	fi, err := os.Stat(linkPath)
	if err != nil {
		return strings.Join(append(out, "stat-follows=no("+fmt.Sprintf("%q", err.Error())+")"), " ")
	}
	ti, err := os.Stat(targetPath)
	same := err == nil && os.SameFile(fi, ti)
	out = append(out, fmt.Sprintf("stat=OK mode=%v reaches-target=%v", fi.Mode(), same))
	if fi.IsDir() {
		es, err := os.ReadDir(linkPath)
		if err != nil {
			out = append(out, "readdir-err="+fmt.Sprintf("%q", err.Error()))
		} else {
			out = append(out, fmt.Sprintf("readdir=%d", len(es)))
		}
	}
	return strings.Join(out, " ")
}

func p2() {
	mkFile(root, "tf")
	d := mkDirHeld(root, "td")
	if d.h != syscall.InvalidHandle {
		mkFile(d, "inner")
		mkDir(d, "sub")
		closeH(d.h)
	}
	type tc struct {
		what   string
		isDir  bool
		target string // as written into the link
		real   string // full path of what it should reach
	}
	cases := []tc{
		{"file-kind relative", false, "tf", root.join("tf")},
		{"dir-kind relative", true, "td", root.join("td")},
		{"file-kind absolute", false, root.join("tf"), root.join("tf")},
		{"dir-kind absolute", true, root.join("td"), root.join("td")},
		{"file-kind relative-forward-slash", false, "td/inner", root.join(`td\inner`)},
		{"dir-kind relative-forward-slash", true, "td/sub", root.join(`td\sub`)},
		{"file-kind absolute-forward-slash", false, filepath.ToSlash(root.join("tf")), root.join("tf")},
		{"dir-kind absolute-forward-slash", true, filepath.ToSlash(root.join("td")), root.join("td")},
	}
	for _, c := range cases {
		guard("P2a", c.what, func() {
			n := uniq("l2a")
			st, at := symlinkPlain(root, n, c.isDir, c.target)
			facts := at
			if st == 0 {
				facts = followFacts(root.join(n), c.real)
			}
			line("P2a", "fsctl no-privilege-change "+c.what, st, facts)
		})
		guard("P2b", c.what, func() {
			n := uniq("l2b")
			acq, st, at := symlinkPriv(root, n, c.isDir, c.target)
			facts := "RtlAcquirePrivilege=" + acq.String() + " " + at
			if st == 0 {
				facts = "RtlAcquirePrivilege=" + acq.String() + " " + followFacts(root.join(n), c.real)
			}
			line("P2b", "fsctl with-privilege "+c.what, st, facts)
		})
		guard("P2c", c.what, func() {
			n := uniq("l2c")
			err := symlinkWin32(root.join(n), c.isDir, c.target)
			if err != nil {
				line("P2c", "CreateSymbolicLinkW flag2 "+c.what, winErr(err))
				return
			}
			line("P2c", "CreateSymbolicLinkW flag2 "+c.what, "OK", followFacts(root.join(n), c.real))
		})
	}
}

// ---- rename

// rename opens name in parent for DELETE and renames it to newName under to, never replacing.
func rename(parent dir, name string, to dir, newName string, class, flags uint32) (status, string) {
	h, st := openObj(parent, name, delAccess)
	if h == syscall.InvalidHandle {
		return st, "at=open"
	}
	defer closeH(h)
	info := &renameInformation{Flags: flags, RootDirectory: to.h}
	u := utf16.Encode([]rune(newName))
	copy(info.FileName[:], u)
	info.FileNameLength = uint32(len(u) * 2)
	return setInfo(h, unsafe.Pointer(info), unsafe.Sizeof(*info), class), ""
}

var renameVariants = []struct {
	id, name     string
	class, flags uint32
}{
	{"P3a", "class10", classRename, 0},
	{"P3b", "class65 flags=0", classRenameEx, 0},
	{"P3c", "class65 flags=POSIX", classRenameEx, 2},
}

func p3() {
	mkFile(root, "p3target")
	mkDirWithFile(root, "p3targetdir")
	mkFile(dst, "p3vtarget")
	for _, v := range renameVariants {
		for _, src := range []string{"file", "dir-with-file", "symlink", "junction"} {
			for _, onto := range []string{"free-name", "existing-file", "existing-empty-dir", "existing-symlink"} {
				what := v.name + " " + src + " to " + onto
				guard(v.id, what, func() {
					s, d := uniq("s3"), uniq("d3")
					switch src {
					case "file":
						mkFile(root, s)
					case "dir-with-file":
						mkDirWithFile(root, s)
					case "symlink":
						if !mkSymlink(root, s, false, "p3target") {
							line(v.id, what, "SKIPPED", "no symlink")
							return
						}
					case "junction":
						if !mkJunction(root, s, root.join("p3targetdir")) {
							line(v.id, what, "SKIPPED", "no junction")
							return
						}
					}
					switch onto {
					case "existing-file":
						mkFile(dst, d)
					case "existing-empty-dir":
						mkDir(dst, d)
					case "existing-symlink":
						if !mkSymlink(dst, d, false, "p3vtarget") {
							line(v.id, what, "SKIPPED", "no symlink")
							return
						}
					}
					st, at := rename(root, s, dst, d, v.class, v.flags)
					line(v.id, what, st, at, "source="+look(root, s), "dest="+look(dst, d))
				})
			}
		}
	}
}

// ---- P4

func where(name string, places map[string]string) string {
	var keys []string
	for k := range places {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	var found []string
	for _, k := range keys {
		if _, err := os.Lstat(places[k] + `\` + name); err == nil {
			found = append(found, k)
		}
	}
	if found == nil {
		return "landed=nowhere-seen"
	}
	return "landed=" + strings.Join(found, ",")
}

func createThrough(held syscall.Handle, name string) status {
	h, st := ntCreate(held, name, fileAccess, 0, attrNormal, fileCreate, optNonDirectory)
	closeH(h)
	return st
}

func p4() {
	for _, v := range []struct {
		name         string
		class, flags uint32
	}{{"class10", classRename, 0}, {"class65 POSIX", classRenameEx, 2}} {
		for _, holder := range []struct{ id, what string }{
			{"P4a", "holding the directory itself"},
			{"P4b", "holding a directory below"},
			{"P4c", "holding a file below"},
		} {
			what := v.name + " rename directory while " + holder.what
			guard(holder.id, what, func() {
				s, d := uniq("s4"), uniq("d4")
				top := mkDirHeld(root, s)
				if top.h == syscall.InvalidHandle {
					line(holder.id, what, "SKIPPED")
					return
				}
				mkDir(top, "sub")
				mkFile(top, "f")
				var held syscall.Handle
				var st status
				switch holder.id {
				case "P4a":
					held = top.h
				case "P4b":
					held, st = ntCreate(top.h, "sub", dirAccess, 0, 0, fileOpen, optDirectory|optBackupIntent)
					closeH(top.h)
				case "P4c":
					held, st = ntCreate(top.h, "f", fileAccess, 0, 0, fileOpen, optNonDirectory)
					closeH(top.h)
				}
				if held == syscall.InvalidHandle {
					line(holder.id, what, st, "at=open-held")
					return
				}
				defer closeH(held)
				st, at := rename(root, s, root, d, v.class, v.flags)
				line(holder.id, what, st, at, "old="+look(root, s), "new="+look(root, d))
				if holder.id != "P4a" || st != 0 {
					return
				}
				decoy := uniq("decoy4")
				mkDir(root, decoy)
				places := map[string]string{"old-name": root.join(s), "new-name": root.join(d), "junction-target": root.join(decoy)}
				st = createThrough(held, "after-rename")
				line("P4d", v.name+" create through held handle after rename", st, where("after-rename", places))
				if !mkJunction(root, s, root.join(decoy)) {
					line("P4e", v.name+" create through held handle with junction at old name", "SKIPPED", "no junction")
					return
				}
				delete(places, "old-name") // it now leads to junction-target
				st = createThrough(held, "after-junction")
				line("P4e", v.name+" create through held handle with junction at old name", st, where("after-junction", places))
			})
		}
	}
}

// ---- P5

func dispose(h syscall.Handle, class uint32) status {
	if class == classDispositionEx {
		flags := uint32(0x1 | 0x2 | 0x10) // DELETE | POSIX_SEMANTICS | IGNORE_READONLY_ATTRIBUTE
		return setInfo(h, unsafe.Pointer(&flags), 4, class)
	}
	del := byte(1)
	return setInfo(h, unsafe.Pointer(&del), 1, class)
}

var dispositions = []struct {
	id, name string
	class    uint32
}{
	{"P5a", "class64 DELETE|POSIX|IGNORE_READONLY", classDispositionEx},
	{"P5b", "class13", classDisposition},
}

func p5() {
	for _, v := range dispositions {
		for _, kind := range []string{"file", "readonly-file", "empty-dir", "full-dir", "file-symlink", "dir-symlink", "junction"} {
			what := v.name + " " + kind
			guard(v.id, what, func() {
				n, t := uniq("s5"), uniq("t5")
				targetKind := ""
				ok := true
				switch kind {
				case "file":
					mkFile(root, n)
				case "readonly-file":
					mkFileAttr(root, n, "data", attrReadonly)
				case "empty-dir":
					mkDir(root, n)
				case "full-dir":
					mkDirWithFile(root, n)
				case "file-symlink":
					mkFile(root, t)
					targetKind = "file"
					ok = mkSymlink(root, n, false, t)
				case "dir-symlink":
					mkDirWithFile(root, t)
					targetKind = "dir"
					ok = mkSymlink(root, n, true, t)
				case "junction":
					mkDirWithFile(root, t)
					targetKind = "dir"
					ok = mkJunction(root, n, root.join(t))
				}
				if !ok {
					line(v.id, what, "SKIPPED", "no link")
					return
				}
				h, st := openObj(root, n, delAccess)
				if h == syscall.InvalidHandle {
					line(v.id, what, st, "at=open")
					return
				}
				st = dispose(h, v.class)
				before := "while-open=" + look(root, n)
				closeH(h)
				facts := []string{before, "after-close=" + look(root, n)}
				switch targetKind {
				case "file":
					b, err := os.ReadFile(root.join(t))
					facts = append(facts, fmt.Sprintf("target-intact=%v", err == nil && string(b) == "data"))
				case "dir":
					b, err := os.ReadFile(root.join(t) + `\inner`)
					facts = append(facts, fmt.Sprintf("target-and-contents-intact=%v", err == nil && string(b) == "data"))
				}
				line(v.id, what, st, facts...)
			})
		}
	}
}

// ---- P6

const waitArg = "-probe-wait"

func copyExe(name string) error {
	self, err := os.Executable()
	if err != nil {
		return err
	}
	in, err := os.Open(self)
	if err != nil {
		return err
	}
	defer in.Close()
	h, st := ntCreate(root.h, name, fileAccess, 0, attrNormal, fileCreate, optNonDirectory)
	if h == syscall.InvalidHandle {
		return fmt.Errorf("NtCreateFile %v", st)
	}
	out := os.NewFile(uintptr(h), root.join(name))
	_, err = io.Copy(out, in)
	if cerr := out.Close(); err == nil {
		err = cerr
	}
	return err
}

// startChild runs the copy and returns a function that ends it by closing its stdin.
func startChild(path string) (func() string, error) {
	cmd := exec.Command(path, waitArg)
	stdin, err := cmd.StdinPipe()
	if err != nil {
		return nil, err
	}
	stdout, err := cmd.StdoutPipe()
	if err != nil {
		return nil, err
	}
	if err := cmd.Start(); err != nil {
		return nil, err
	}
	stop := func() string {
		stdin.Close()
		done := make(chan error, 1)
		go func() { done <- cmd.Wait() }()
		select {
		case err := <-done:
			if err != nil {
				return "child-exit=" + fmt.Sprintf("%q", err.Error())
			}
			return ""
		case <-time.After(30 * time.Second):
			cmd.Process.Kill()
			<-done
			return "child-exit=killed-after-timeout"
		}
	}
	ready := make(chan error, 1)
	go func() {
		_, err := bufio.NewReader(stdout).ReadString('\n')
		ready <- err
	}()
	select {
	case err = <-ready:
	case <-time.After(30 * time.Second):
		err = fmt.Errorf("child not ready in 30s")
	}
	if err != nil {
		stop()
		return nil, err
	}
	return stop, nil
}

func p6() {
	cases := []struct {
		id, what     string
		class, flags uint32
		isRename     bool
	}{
		{"P6a", "running exe exclusive rename class10", classRename, 0, true},
		{"P6b", "running exe exclusive rename class65 POSIX", classRenameEx, 2, true},
		{"P6c", "running exe delete class64", classDispositionEx, 0, false},
		{"P6d", "running exe delete class13", classDisposition, 0, false},
	}
	for _, c := range cases {
		guard(c.id, c.what, func() {
			n := uniq("s6") + ".exe"
			if err := copyExe(n); err != nil {
				line(c.id, c.what, "SKIPPED", "copy: "+fmt.Sprintf("%q", err.Error()))
				return
			}
			stop, err := startChild(root.join(n))
			if err != nil {
				line(c.id, c.what, "SKIPPED", "start: "+fmt.Sprintf("%q", err.Error()))
				return
			}
			stopped := false
			defer func() {
				if !stopped {
					stop()
				}
			}()
			var st status
			var facts []string
			if c.isRename {
				d := uniq("d6") + ".exe"
				var at string
				st, at = rename(root, n, root, d, c.class, c.flags)
				facts = []string{at, "old=" + look(root, n), "new=" + look(root, d)}
			} else {
				h, ost := openObj(root, n, delAccess)
				if h == syscall.InvalidHandle {
					st, facts = ost, []string{"at=open"}
				} else {
					st = dispose(h, c.class)
					closeH(h)
					facts = []string{"after-close-while-running=" + look(root, n)}
				}
			}
			exit := stop()
			stopped = true
			if !c.isRename {
				facts = append(facts, "after-child-exit="+look(root, n))
			}
			line(c.id, c.what, st, append(facts, exit)...)
		})
	}
}

// ---- P7

func names(path string) (map[string]bool, error) {
	es, err := os.ReadDir(path)
	m := map[string]bool{}
	for _, e := range es {
		m[e.Name()] = true
	}
	return m, err
}

func newNames(before, after map[string]bool) []string {
	out := []string{}
	for n := range after {
		if !before[n] {
			out = append(out, n)
		}
	}
	sort.Strings(out)
	return out
}

func remove(parent dir, name string) {
	h, st := openObj(parent, name, delAccess)
	if h == syscall.InvalidHandle {
		setupFail(fmt.Sprintf("cleanup open %q", name), st)
		return
	}
	if st := dispose(h, classDispositionEx); st != 0 {
		if st = dispose(h, classDisposition); st != 0 {
			setupFail(fmt.Sprintf("cleanup delete %q", name), st)
		}
	}
	closeH(h)
}

func p7() {
	check := func(id, name, note string, sub *dir) {
		what := fmt.Sprintf("FILE_CREATE %q%s", name, note)
		guard(id, what, func() {
			before, _ := names(root.path)
			var subBefore map[string]bool
			if sub != nil {
				subBefore, _ = names(sub.path)
			}
			h, st := ntCreate(root.h, name, fileAccess, 0, attrNormal, fileCreate, optNonDirectory)
			facts := ""
			if h != syscall.InvalidHandle {
				facts = tagInfo(h)
				closeH(h)
			}
			after, err := names(root.path)
			added := newNames(before, after)
			facts += fmt.Sprintf(" readdir-new=%q", added)
			if err != nil {
				facts += fmt.Sprintf(" readdir-err=%q", err.Error())
			}
			var subAdded []string
			if sub != nil {
				a, _ := names(sub.path)
				subAdded = newNames(subBefore, a)
				facts += fmt.Sprintf(" readdir-new-in-a=%q", subAdded)
			}
			line(id, what, st, strings.TrimSpace(facts))
			for _, n := range added {
				remove(root, n)
			}
			for _, n := range subAdded {
				remove(*sub, n)
			}
		})
	}
	check("P7a", "a/b", " (no a)", nil)
	check("P7b", `a\b`, " (no a)", nil)
	a := mkDirHeld(root, "a")
	if a.h != syscall.InvalidHandle {
		check("P7c", "a/b", " (a is a directory)", &a)
		check("P7d", `a\b`, " (a is a directory)", &a)
		closeH(a.h)
	}
	for i, n := range []string{".", "..", "", "x:stream", "NUL", "trailing.", "trailing "} {
		check("P7"+string(rune('e'+i)), n, "", nil)
	}
}

// ---- main

func cleanup(tmp string) {
	// Clear read-only bits; WalkDir does not follow symlinks or junctions.
	filepath.WalkDir(tmp, func(p string, d fs.DirEntry, err error) error {
		if err == nil && d.Type().IsRegular() {
			os.Chmod(p, 0o666)
		}
		return nil
	})
	var err error
	for i := 0; i < 20; i++ {
		if err = os.RemoveAll(tmp); err == nil {
			return
		}
		time.Sleep(250 * time.Millisecond)
	}
	line("CLEANUP", "remove "+tmp, "FAILED", fmt.Sprintf("%q", err.Error()))
}

func main() {
	if len(os.Args) > 1 && os.Args[1] == waitArg {
		fmt.Println("ready")
		io.Copy(io.Discard, os.Stdin)
		return
	}
	if runtime.GOARCH != "amd64" {
		fmt.Println("warning: written for x64, running as " + runtime.GOARCH)
	}
	tmp, err := os.MkdirTemp("", "probe769-")
	if err != nil {
		fmt.Println("MkdirTemp:", err)
		return
	}
	defer cleanup(tmp)
	abs, err := filepath.Abs(tmp)
	if err != nil {
		fmt.Println("Abs:", err)
		return
	}
	nt := `\??\` + abs
	if strings.HasPrefix(abs, `\\`) {
		nt = `\??\UNC\` + abs[2:]
	}
	h, st := ntCreate(0, nt, dirAccess, 0, 0, fileOpen, optDirectory|optBackupIntent)
	if h == syscall.InvalidHandle {
		line("SETUP", "open root "+abs, st)
		return
	}
	root = dir{h, abs}
	defer closeH(root.h)
	guard("INFO", "header", func() { header(abs) })
	dst = mkDirHeld(root, "dst")
	defer closeH(dst.h)
	guard("INFO", "choose symlink method", chooseSymMethod)

	for i, f := range []func(){p1, p2, p3, p4, p5, p6, p7} {
		guard(fmt.Sprintf("P%d", i+1), "section", f)
	}
}

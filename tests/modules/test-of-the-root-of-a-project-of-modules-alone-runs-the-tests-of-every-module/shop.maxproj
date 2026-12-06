// test: .
// expect-exit: 0
// expect-stdout: 2 tests across 2 files.
public function shop() returns ExitCode
	Build.build(".")
	return 0
end 'shop'

// maxon: qualify app/bare.maxtest
// expect-exit: 0
// expect-stdout: qualified 1 names in 1 files
public function shop() returns ExitCode
	Build.build(".")
	return 0
end 'shop'

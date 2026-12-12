// maxon: qualify app/bare.maxtest
// expect-exit: 0
// expect-stdout: qualified 1 name in 1 file
public function shop() returns ExitCode
	Build.build(".")
	return 0
end 'shop'

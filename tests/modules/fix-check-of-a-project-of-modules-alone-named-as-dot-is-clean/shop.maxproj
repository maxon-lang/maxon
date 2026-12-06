// maxon: fix --check .
// expect-exit: 0
// expect-stdout: by the code of the first: none
public function shop() returns ExitCode
	Build.build(".")
	return 0
end 'shop'

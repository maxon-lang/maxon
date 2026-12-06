// maxon: check app/starts.maxtest
// expect-exit: 0
public function shop() returns ExitCode
	Build.build(".")
	return 0
end 'shop'

// test: app/starts.maxtest
// expect-exit: 0
// expect-stdout: 1 test across 1 file.
public function shop() returns ExitCode
	Build.build(".")
	return 0
end 'shop'

// build:
//> Compiled the build runner (app.maxproj)
//> Compiled -> <exe>.maxon/app
// expect-file: .maxon/app
public function app() returns ExitCode
	Build.build(".")
	return 0
end 'app'

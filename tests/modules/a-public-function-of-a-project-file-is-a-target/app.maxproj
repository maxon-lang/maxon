// build:
//> Compiled the build runner (app.maxproj)
// expect-file: .maxon/app
public function app() returns ExitCode
	Build.build(".")
	return 0
end 'app'

// build:
// expect-exit: 1
//> Compiled the build runner (app.maxproj)
//> Compiled the build runner (app.maxproj)
//> Compiled the build runner (app.maxproj)
//> Compiled the build runner (app.maxproj)
//> Compiled the build runner (app.maxproj)
//> Compiled the build runner (app.maxproj)
//> Compiled the build runner (app.maxproj)
//> Compiled the build runner (app.maxproj)
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj delegates more than 8 deep, which is a cycle.
export function app() returns ExitCode
	Build.delegate(".")
	return 0
end 'app'

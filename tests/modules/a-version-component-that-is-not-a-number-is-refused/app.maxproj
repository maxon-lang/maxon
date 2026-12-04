// build:
// expect-exit: 1
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj's `version` component `x` is not a number
export function app() returns ExitCode
	Build.build(".", output: "program", version: "1.x.0")
	return 0
end 'app'

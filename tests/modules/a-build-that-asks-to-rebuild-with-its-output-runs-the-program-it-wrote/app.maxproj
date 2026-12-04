// build:
// expect-stdout: Compiled the build runner (app.maxproj)
// expect-stdout: Repeating this build with the program it just wrote,
// expect-stdout: the second stage ran with build
export function app() returns ExitCode
	Build.build(".", output: "program", rebuildWithOutput: true)
	return 0
end 'app'

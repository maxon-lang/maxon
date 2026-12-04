// build:
// expect-exit: 1
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj described 2 builds in one run, and a target or a task describes one. Give each build its own.
export function app() returns ExitCode
	Build.build(".", output: "program")
	Build.build(".", output: "program-again")
	return 0
end 'app'

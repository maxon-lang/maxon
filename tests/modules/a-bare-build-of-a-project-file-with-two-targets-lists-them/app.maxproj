// build:
// expect-exit: 1
//> first-target
//> second-target
// expect-stderr: error: app.maxproj declares 2 targets. Name one:
export function first_target() returns ExitCode
	Build.build(".", output: "first")
	return 0
end 'first_target'

export function second_target() returns ExitCode
	Build.build(".", output: "second")
	return 0
end 'second_target'

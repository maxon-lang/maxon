// build: second-target
//> Compiled the build runner (app.maxproj)
// expect-file: second
export function first_target() returns ExitCode
	Build.build(".", output: "first")
	return 0
end 'first_target'

export function second_target() returns ExitCode
	Build.build(".", output: "second")
	return 0
end 'second_target'

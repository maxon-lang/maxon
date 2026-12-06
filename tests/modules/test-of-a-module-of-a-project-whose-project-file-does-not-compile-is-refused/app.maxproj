// test: sub
// expect-exit: 2
// expect-stderr: app.maxproj could not be built
export function app() returns ExitCode
	Build.build(".")
	return "not an exit code"
end 'app'

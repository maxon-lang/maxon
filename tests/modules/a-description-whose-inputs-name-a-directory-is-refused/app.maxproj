// build:
// expect-exit: 1
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj's `inputs` holds `lib`, which is a directory, not a file
export function app() returns ExitCode
	Build.build(".", inputs: ["lib"])
	return 0
end 'app'

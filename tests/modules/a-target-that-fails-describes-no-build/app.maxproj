// build:
// expect-exit: 3
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj exited with 3 and described no build
export function app() returns ExitCode
	return 3
end 'app'

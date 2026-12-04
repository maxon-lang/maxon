// build:
// expect-exit: 1
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj named 2 sources, and a build compiles one source root.
export function app() returns ExitCode
	Build.buildWithConfig(BuildConfig.create([".", "lib"]))
	return 0
end 'app'

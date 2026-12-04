// build:
// expect-exit: 1
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj states both a `directory` and `sources`.
export function app() returns ExitCode
	Build.buildWithConfig(BuildConfig.create(["."], directory: "."))
	return 0
end 'app'

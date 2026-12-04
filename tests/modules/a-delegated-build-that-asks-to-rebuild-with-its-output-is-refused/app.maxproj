// build:
// expect-exit: 1
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj states both a `directory` and `rebuild_with_output`.
export function app() returns ExitCode
	Build.buildWithConfig(BuildConfig.create(StringArray.create(0), directory: ".", rebuildWithOutput: true))
	return 0
end 'app'

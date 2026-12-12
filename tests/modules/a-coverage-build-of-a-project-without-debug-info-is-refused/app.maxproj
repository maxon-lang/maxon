// build: --coverage
//> Compiled the build runner (app.maxproj)
// expect-exit: 1
// expect-stderr: error: --coverage requires the debug-info sidecar, which the project file's `debug_info: false` turns off: set it to true, or build without --coverage
export function build() returns ExitCode
	Build.buildWithConfig(BuildConfig.create(["."], output: "program", debug_info: false))
	return 0
end 'build'

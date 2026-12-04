// build: --target=arm64-macos
// expect-exit: 1
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj's `version` component `2048` does not fit a macOS LC_SOURCE_VERSION, whose component 2 holds 0 to 1023
export function app() returns ExitCode
	Build.build(".", output: "program", version: "1.2048.0")
	return 0
end 'app'

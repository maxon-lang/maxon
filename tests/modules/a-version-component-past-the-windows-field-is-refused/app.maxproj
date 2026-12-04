// build: --target=x64-windows
// expect-exit: 1
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj's `version` component `70000` does not fit a Windows version resource, whose component 2 holds 0 to 65535
export function app() returns ExitCode
	Build.build(".", output: "program", version: "1.70000.0")
	return 0
end 'app'

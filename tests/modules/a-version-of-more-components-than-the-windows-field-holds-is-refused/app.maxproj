// build: --target=x64-windows
// expect-exit: 1
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj's `version` has 5 components, and a Windows version resource holds 4
export function app() returns ExitCode
	Build.build(".", output: "program", version: "1.2.3.4.5")
	return 0
end 'app'

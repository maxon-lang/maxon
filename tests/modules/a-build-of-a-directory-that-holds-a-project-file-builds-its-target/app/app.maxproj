// build: app
//> Compiled the build runner (app.maxproj)
//> Compiled -> <exe>app/out/app
// expect-file: app/out/app
export function app() returns ExitCode
	Build.build("src", output: "out/app")
	return 0
end 'app'

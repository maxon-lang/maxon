// build: --heap-profile
//> Compiled the build runner (app.maxproj)
//> Compiled -> <exe>program
// expect-file: program
export function app() returns ExitCode
	Build.build(".", output: "program")
	return 0
end 'app'

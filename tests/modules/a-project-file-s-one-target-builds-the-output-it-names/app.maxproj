// build:
//> Compiled the build runner (app.maxproj)
// expect-file: program
export function build() returns ExitCode
	Build.build(".", output: "program")
	return 0
end 'build'

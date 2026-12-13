// build: app
//> Compiled the build runner (app.maxproj)
//> Compiled the build runner (app.maxproj)
//> Compiled -> <exe>./real
// expect-file: real
export function app() returns ExitCode
	Build.delegate(".", target: "real-one")
	return 0
end 'app'

export function real_one() returns ExitCode
	Build.build(".", output: "real")
	return 0
end 'real_one'

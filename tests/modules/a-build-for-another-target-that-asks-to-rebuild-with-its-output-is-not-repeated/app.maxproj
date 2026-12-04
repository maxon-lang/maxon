// build: --target=x64-linux
// unsupported-targets: x64-linux
// expect-stdout: Not repeating this build with the program it wrote: program is built for x64-linux, and this host is
export function app() returns ExitCode
	Build.build(".", output: "program", rebuildWithOutput: true)
	return 0
end 'app'

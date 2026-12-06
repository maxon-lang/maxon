// test: src/app
// expect-exit: 0
// expect-stdout: 1 test across 1 file.
export function app() returns ExitCode
	Build.build("src")
	return 0
end 'app'

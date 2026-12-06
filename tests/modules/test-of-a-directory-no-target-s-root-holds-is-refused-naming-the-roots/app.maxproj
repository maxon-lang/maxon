// test: tools
// expect-exit: 2
// expect-stderr: E1905
// expect-stderr: src
export function app() returns ExitCode
	Build.build("src")
	return 0
end 'app'

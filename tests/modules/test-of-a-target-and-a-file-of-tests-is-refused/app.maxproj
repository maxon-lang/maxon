// test: app lib/lib.maxtest
// expect-exit: 2
// expect-stderr: test: 'app' names a target of a project, and lib/lib.maxtest is a `.maxtest` file, which no target holds
export function app() returns ExitCode
	Build.build(".")
	return 0
end 'app'

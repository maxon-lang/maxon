// build: app
// expect-exit: 1
// expect-stderr: E3054
// expect-stderr: remove its `throws` clause, or remove `export` if it is a helper
enum Failure implements Error
	broke
end 'Failure'

export function app() returns ExitCode
	Build.build(".")
	return 0
end 'app'

export function helper() returns ExitCode throws Failure
	throw Failure.broke
end 'helper'

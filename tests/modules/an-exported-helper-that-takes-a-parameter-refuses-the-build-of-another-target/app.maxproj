// build: app
// expect-exit: 1
// expect-stderr: E3225
// expect-stderr: Function 'helper' must take no parameters
// expect-stderr: remove `export` if it is a helper
export function app() returns ExitCode
	Build.build(".")
	return 0
end 'app'

export function helper(code ExitCode) returns ExitCode
	return code
end 'helper'

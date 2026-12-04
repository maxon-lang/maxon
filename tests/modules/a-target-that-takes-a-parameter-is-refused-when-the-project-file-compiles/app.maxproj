// build:
// expect-exit: 1
// expect-stderr: E3225
// expect-stderr: Function 'helper' must take no parameters; every exported function of this file is a target or task, so give it no parameters, or remove `export` if it is a helper
// expect-stderr: error: app.maxproj could not be built
export function helper(code ExitCode) returns ExitCode
	return code
end 'helper'

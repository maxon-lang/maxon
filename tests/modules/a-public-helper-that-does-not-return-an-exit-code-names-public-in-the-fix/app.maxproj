// build: app
// expect-exit: 1
// expect-stderr: E3002
// expect-stderr: Function 'helper' must return ExitCode
// expect-stderr: remove `public` if it is a helper
export function app() returns ExitCode
	Build.build(".")
	return 0
end 'app'

public function helper() returns String
	return ""
end 'helper'

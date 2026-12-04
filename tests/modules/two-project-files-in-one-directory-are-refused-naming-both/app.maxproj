// build:
// expect-exit: 1
// expect-stderr: app.maxproj and
// expect-stderr: other.maxproj are both in one directory, which holds one .maxproj file at most
export function app() returns ExitCode
	Build.build(".")
	return 0
end 'app'

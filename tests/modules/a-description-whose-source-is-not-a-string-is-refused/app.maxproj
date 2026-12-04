// build:
// expect-exit: 1
//> Compiled the build runner (app.maxproj)
// expect-stderr: error: app.maxproj's `sources` is not a list of strings
export function app() returns ExitCode
	let destination = try Process.environmentVariable("MAXON_BUILD_DESCRIPTION") otherwise return 1
	let path = try FilePath.from(destination) otherwise return 1
	try File.writeText(path, content: "\{\"output\": \"program\", \"sources\": [7]\}") otherwise return 1
	return 0
end 'app'

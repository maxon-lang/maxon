// test: app
// expect-stdout: src/lib/lib.maxtest:
// expect-stdout: ✓ zero is zero
// expect-stdout: 1 test across 1 file.
export function app() returns ExitCode
	Build.build("src")
	return 0
end 'app'

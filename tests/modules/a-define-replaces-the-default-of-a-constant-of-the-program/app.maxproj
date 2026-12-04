// build: --define=Greeting=cli --define=settings.Channel=nightly
// expect-stdout: Compiled the build runner (app.maxproj)
// expect-stdout: cli nightly manifest
export function app() returns ExitCode
	Build.build(".", output: "program", defines: ["Greeting=manifest", "Edition=manifest"], rebuildWithOutput: true)
	return 0
end 'app'

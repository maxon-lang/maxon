export class RestartCoordinator {
	private running: Promise<void> | undefined;
	private followUp: Promise<void> | undefined;

	constructor(private readonly restart: () => Promise<void>) { }

	request(): Promise<void> {
		if (this.followUp !== undefined) {
			return this.followUp;
		}

		if (this.running === undefined) {
			return this.start();
		}

		this.followUp = this.running
			.catch(() => undefined)
			.then(() => {
				this.followUp = undefined;
				return this.start();
			});

		return this.followUp;
	}

	private start(): Promise<void> {
		const run: Promise<void> = (async () => this.restart())().finally(() => {
			if (this.running === run) {
				this.running = undefined;
			}
		});
		this.running = run;

		return run;
	}
}

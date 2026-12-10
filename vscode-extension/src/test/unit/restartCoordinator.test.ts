import * as assert from 'assert';
import { RestartCoordinator } from '../../restartCoordinator';

interface Run {
	index: number;
	finish(): void;
	fail(error: Error): void;
}

class ControlledRestart {
	started: Run[] = [];
	active = 0;
	mostActive = 0;

	run = (): Promise<void> => {
		this.active++;
		this.mostActive = Math.max(this.mostActive, this.active);

		return new Promise<void>((resolve, reject) => {
			this.started.push({
				index: this.started.length,
				finish: () => {
					this.active--;
					resolve();
				},
				fail: (error: Error) => {
					this.active--;
					reject(error);
				}
			});
		});
	};
}

async function settle(): Promise<void> {
	for (let turn = 0; turn < 10; turn++) {
		await Promise.resolve();
	}
}

suite('RestartCoordinator.request', () => {
	test('a request made as the running restart settles joins the queued follow-up instead of starting a second run', async () => {
		const restart = new ControlledRestart();
		const coordinator = new RestartCoordinator(restart.run);

		const first = coordinator.request();
		const queued = coordinator.request();
		const rejoined = first.then(() => coordinator.request());

		restart.started[0].finish();
		await settle();

		assert.strictEqual(restart.started.length, 2);
		assert.strictEqual(restart.mostActive, 1);

		restart.started[1].finish();
		await Promise.all([queued, rejoined]);
		await settle();

		assert.strictEqual(restart.started.length, 2);
	});

	test('a request with nothing running starts a restart at once', async () => {
		const restart = new ControlledRestart();
		const coordinator = new RestartCoordinator(restart.run);

		const done = coordinator.request();
		assert.strictEqual(restart.started.length, 1);

		restart.started[0].finish();
		await done;
	});

	test('requests after a restart finished each start their own', async () => {
		const restart = new ControlledRestart();
		const coordinator = new RestartCoordinator(restart.run);

		const first = coordinator.request();
		restart.started[0].finish();
		await first;

		const second = coordinator.request();
		assert.strictEqual(restart.started.length, 2);
		restart.started[1].finish();
		await second;
	});

	test('requests that arrive during a restart coalesce into exactly one follow-up', async () => {
		const restart = new ControlledRestart();
		const coordinator = new RestartCoordinator(restart.run);

		const first = coordinator.request();
		const second = coordinator.request();
		const third = coordinator.request();
		await settle();

		assert.strictEqual(restart.started.length, 1, 'the follow-up must wait for the restart in flight');

		restart.started[0].finish();
		await first;
		await settle();

		assert.strictEqual(restart.started.length, 2, 'both late requests share one follow-up');

		restart.started[1].finish();
		await Promise.all([second, third]);
		await settle();

		assert.strictEqual(restart.started.length, 2);
		assert.strictEqual(restart.mostActive, 1, 'two restarts were never in flight together');
	});

	test('a request that arrives during the follow-up schedules one more', async () => {
		const restart = new ControlledRestart();
		const coordinator = new RestartCoordinator(restart.run);

		const first = coordinator.request();
		const second = coordinator.request();

		restart.started[0].finish();
		await first;
		await settle();

		const third = coordinator.request();
		await settle();
		assert.strictEqual(restart.started.length, 2);

		restart.started[1].finish();
		await second;
		await settle();
		assert.strictEqual(restart.started.length, 3);

		restart.started[2].finish();
		await third;
		assert.strictEqual(restart.mostActive, 1);
	});

	test('a failed restart rejects its own request and does not stop the follow-up', async () => {
		const restart = new ControlledRestart();
		const coordinator = new RestartCoordinator(restart.run);

		const first = coordinator.request();
		const second = coordinator.request();
		const firstOutcome = assert.rejects(first, /the server did not start/);

		restart.started[0].fail(new Error('the server did not start'));
		await firstOutcome;
		await settle();

		assert.strictEqual(restart.started.length, 2);
		restart.started[1].finish();
		await second;
	});
});

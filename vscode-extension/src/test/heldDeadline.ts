import * as assert from 'assert';
import { DeadlineClock } from '../compilerProcess';

/** A deadline the test passes by hand, so the command is at the point the case needs when it does. */
export class HeldDeadline {
	private fire: (() => void) | undefined;

	readonly clock: DeadlineClock = (_ms, fire) => {
		this.fire = fire;
		return () => { this.fire = undefined; };
	};

	pass(): void {
		assert.ok(this.fire, 'the command was given no deadline, or its deadline was cleared');
		this.fire();
	}
}

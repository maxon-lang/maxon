import * as assert from 'assert';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import { DapCommand, holdsProjectFile, isProgramSource, MaxonDebugType, parseMaxonTestVerdict } from '../../debugModel';
import { untrustedDebugRefusal, UntrustedDebugRefusal } from '../../workspaceTrust';

suite('debug model', () => {
	test('uses the maxon debugger type and dap subcommand', () => {
		assert.strictEqual(MaxonDebugType, 'maxon');
		assert.strictEqual(DapCommand, 'dap');
	});

	test('parseMaxonTestVerdict accepts the four compiler verdicts and rejects everything else', () => {
		assert.strictEqual(parseMaxonTestVerdict({ verdict: 'passed' }), 'passed');
		assert.strictEqual(parseMaxonTestVerdict({ verdict: 'failed' }), 'failed');
		assert.strictEqual(parseMaxonTestVerdict({ verdict: 'leaked' }), 'leaked');
		assert.strictEqual(parseMaxonTestVerdict({ verdict: 'errored' }), 'errored');
		assert.strictEqual(parseMaxonTestVerdict({ verdict: 'unknown' }), undefined);
		assert.strictEqual(parseMaxonTestVerdict({}), undefined);
		assert.strictEqual(parseMaxonTestVerdict(null), undefined);
	});

	test('isProgramSource matches .maxon files only', () => {
		assert.strictEqual(isProgramSource('main.maxon'), true);
		assert.strictEqual(isProgramSource('calc.maxtest'), false);
		assert.strictEqual(isProgramSource('app.maxproj'), false);
	});

	test('holdsProjectFile detects a .maxproj file in a directory', () => {
		const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'maxon-debug-model-'));
		try {
			assert.strictEqual(holdsProjectFile(dir), false);
			fs.writeFileSync(path.join(dir, 'app.maxproj'), '');
			assert.strictEqual(holdsProjectFile(dir), true);
		} finally {
			fs.rmSync(dir, { recursive: true, force: true });
		}
	});

	test('debugging is refused in an untrusted workspace and permitted in a trusted one', () => {
		assert.strictEqual(untrustedDebugRefusal(false), UntrustedDebugRefusal);
		assert.match(UntrustedDebugRefusal, /trusted workspace/);
		assert.strictEqual(untrustedDebugRefusal(true), undefined);
	});
});

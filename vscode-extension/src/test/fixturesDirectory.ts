import * as fs from 'fs';
import * as path from 'path';

/**
 * Where the end-to-end cases stage their fixture projects: `<checkout>/temp/vscode-e2e/`. The `.maxonignore`
 * that `temp/` carries keeps it out of every walk of the checkout, so the runner opens it as a workspace
 * folder of its own, which the Test Explorer lists by name.
 */
export function fixturesDirectory(checkout: string): string {
    const directory = path.join(checkout, 'temp', 'vscode-e2e');
    fs.mkdirSync(directory, { recursive: true });
    return directory;
}

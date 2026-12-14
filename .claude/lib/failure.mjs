import { basename } from 'node:path';

// Callers read a script's last lines (`| tail`), and Node prints an uncaught error's message above its stack, where a tail
// cuts it off: so the stack goes first and the message is the last line, named by the script that failed.
export function endFailuresWithTheirMessage(scriptUrl) {
  const script = basename(new URL(scriptUrl).pathname);
  process.on('uncaughtException', error => {
    console.error(error?.stack ?? String(error));
    console.error(`${script}: failed: ${error?.message ?? String(error)}`);
    process.exit(1);
  });
}

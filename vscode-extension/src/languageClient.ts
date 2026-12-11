import * as vscode from 'vscode';
import { CloseAction, ErrorHandler, LanguageClient } from 'vscode-languageclient/node';

// `revealOutputChannelOn: Never` quiets only the client's ordinary error notifications. A start
// failure, a crash with no restart left and a failed restart pass `'force'`, which ignores that
// setting.
//
// A server whose connection closes before it answers `initialize` is a compiler without `maxon lsp`:
// a release before it refuses the command and exits at once. That is told apart by the protocol
// alone, never by what the compiler printed, and is not restarted.
//
// The close alone decides it. A server that exits before `initialize` is written can fail the write,
// and `start()` with it, before its close is seen; the failed write destroys the server's input,
// whose close follows. So the close comes in both orders, before or after `start()` has failed.
export class MaxonLanguageClient extends LanguageClient {
	private readonly endedBeforeAnswering = new vscode.EventEmitter<void>();

	/** Fires when the connection closes before the server answered `initialize`. */
	public readonly onEndedBeforeAnswering = this.endedBeforeAnswering.event;

	public override error(message: string, data?: any, _showNotification?: boolean | 'force'): void {
		super.error(message, data, false);
	}

	public override createDefaultErrorHandler(maxRestartCount?: number): ErrorHandler {
		const fallback = super.createDefaultErrorHandler(maxRestartCount);
		return {
			error: fallback.error.bind(fallback),
			closed: () => {
				if (this.initializeResult !== undefined) {
					return fallback.closed();
				}

				this.endedBeforeAnswering.fire();
				return { action: CloseAction.DoNotRestart, handled: true };
			}
		};
	}
}

import * as vscode from 'vscode';

let outputChannel: vscode.LogOutputChannel | null = null;

export function initLogger(channel: vscode.LogOutputChannel) {
	outputChannel = channel;
}

export function log(message: string) {
	if (outputChannel) {
		outputChannel.info(message);
	}
}

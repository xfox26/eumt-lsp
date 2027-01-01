import * as vscode from 'vscode';
import { EuphoriaRunner } from './runner';

let runner: EuphoriaRunner | undefined;

export function activate(context: vscode.ExtensionContext): void {
  runner = new EuphoriaRunner();
  context.subscriptions.push(runner);

  context.subscriptions.push(
    vscode.commands.registerCommand('eumt.runFile', () => runner?.runFile()),
    vscode.commands.registerCommand('eumt.runInTerminal', () => runner?.runInTerminal()),
    vscode.commands.registerCommand('eumt.testFile', () => runner?.testFile()),
    vscode.commands.registerCommand('eumt.translateFile', () => runner?.translateFile()),
    vscode.commands.registerCommand('eumt.openLastExErr', () => runner?.openLastExErr())
  );
}

export function deactivate(): void {
  runner?.dispose();
  runner = undefined;
}

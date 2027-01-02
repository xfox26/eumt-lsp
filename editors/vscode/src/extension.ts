import * as fs from 'node:fs';
import * as path from 'node:path';
import * as vscode from 'vscode';
import {
  LanguageClient,
  LanguageClientOptions,
  ServerOptions,
  TransportKind
} from 'vscode-languageclient/node';
import { EuphoriaRunner } from './runner';

let runner: EuphoriaRunner | undefined;
let client: LanguageClient | undefined;

function resolveServerOptions(context: vscode.ExtensionContext): ServerOptions | undefined {
  const cfg = vscode.workspace.getConfiguration('eumt');
  const configuredLsp = cfg.get<string>('lspPath', '').trim();
  const euiPath = cfg.get<string>('executablePath', 'eui').trim() || 'eui';
  const euCfgPath = cfg.get<string>('euCfgPath', '').trim();

  const extraArgs: string[] = ['--stdio', '--eui', euiPath];
  if (euCfgPath) {
    extraArgs.push('--cfg', euCfgPath);
  }

  // 1. Explicit user setting `eumt.lspPath`
  if (configuredLsp && fs.existsSync(configuredLsp)) {
    return {
      command: configuredLsp,
      args: extraArgs,
      transport: TransportKind.stdio
    };
  }

  // 2. Bundled platform binary under editors/vscode/bin/<platform>-<arch>/ (universal VSIX)
  //    or legacy editors/vscode/bin/ (platform-specific VSIX)
  const exeName = process.platform === 'win32' ? 'eumt-lsp.exe' : 'eumt-lsp';
  const universalBin = context.asAbsolutePath(
    path.join('bin', `${process.platform}-${process.arch}`, exeName)
  );
  if (fs.existsSync(universalBin)) {
    return {
      command: universalBin,
      args: extraArgs,
      transport: TransportKind.stdio
    };
  }
  const bundledBin = context.asAbsolutePath(path.join('bin', exeName));
  if (fs.existsSync(bundledBin)) {
    return {
      command: bundledBin,
      args: extraArgs,
      transport: TransportKind.stdio
    };
  }

  // 3. Monorepo dev fallback: run `src/main.ex` with `eui`
  const repoRoot = path.resolve(context.extensionPath, '..', '..');
  const mainEx = path.join(repoRoot, 'src', 'main.ex');
  const repoCfg = path.join(repoRoot, 'eu.cfg');
  if (fs.existsSync(mainEx)) {
    const euiArgs: string[] = ['-batch'];
    if (fs.existsSync(repoCfg)) {
      euiArgs.push('-c', repoCfg);
    }
    euiArgs.push(mainEx, ...extraArgs);
    return {
      command: euiPath,
      args: euiArgs,
      transport: TransportKind.stdio
    };
  }

  return undefined;
}

function startLanguageClient(context: vscode.ExtensionContext): void {
  const serverOptions = resolveServerOptions(context);
  if (!serverOptions) {
    return;
  }

  const clientOptions: LanguageClientOptions = {
    documentSelector: [
      { scheme: 'file', language: 'euphoriamt' },
      { scheme: 'file', language: 'euphoriamt-eup' }
    ],
    synchronize: {
      fileEvents: [
        vscode.workspace.createFileSystemWatcher('**/eu.cfg'),
        vscode.workspace.createFileSystemWatcher('**/*.{e,ex,exw,exu,eu,eup}')
      ]
    }
  };

  client = new LanguageClient(
    'eumt-lsp',
    'Euphoria MT Language Server',
    serverOptions,
    clientOptions
  );
  context.subscriptions.push(client);
  void client.start();
}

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

  startLanguageClient(context);
}

export function deactivate(): Thenable<void> | undefined {
  runner?.dispose();
  runner = undefined;
  if (!client) {
    return undefined;
  }
  return client.stop();
}

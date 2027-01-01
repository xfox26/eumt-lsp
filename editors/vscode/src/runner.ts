import { spawn, ChildProcess } from 'node:child_process';
import * as fs from 'node:fs';
import * as path from 'node:path';
import * as vscode from 'vscode';
import { mergeErrors, ParsedError, parseEuiOutput, parseExErr } from './exerr';

export class EuphoriaRunner implements vscode.Disposable {
  private readonly outputChannel: vscode.OutputChannel;
  private readonly diagnostics: vscode.DiagnosticCollection;
  private activeProcess: ChildProcess | undefined;
  private lastExErrPath: string | undefined;
  private terminal: vscode.Terminal | undefined;

  constructor() {
    this.outputChannel = vscode.window.createOutputChannel('Euphoria MT');
    this.diagnostics = vscode.languages.createDiagnosticCollection('eumt-exerr');
  }

  dispose(): void {
    this.stopActiveProcess();
    this.outputChannel.dispose();
    this.diagnostics.dispose();
    this.terminal?.dispose();
  }

  private getConfig() {
    const cfg = vscode.workspace.getConfiguration('eumt');
    return {
      euiPath: cfg.get<string>('executablePath', 'eui') || 'eui',
      eucPath: cfg.get<string>('compilerPath', 'euc') || 'euc',
      euCfgPath: cfg.get<string>('euCfgPath', '').trim(),
      autoOpenExErr: cfg.get<boolean>('autoOpenExErr', true),
      cleanExErrBeforeRun: cfg.get<boolean>('cleanExErrBeforeRun', true)
    };
  }

  private async getTargetDocument(): Promise<vscode.TextDocument | undefined> {
    const editor = vscode.window.activeTextEditor;
    if (!editor) {
      void vscode.window.showWarningMessage('No active Euphoria editor.');
      return undefined;
    }
    const doc = editor.document;
    if (doc.isUntitled) {
      void vscode.window.showWarningMessage('Please save the file before running.');
      return undefined;
    }
    if (doc.isDirty) {
      const saved = await doc.save();
      if (!saved) {
        return undefined;
      }
    }
    return doc;
  }

  private stopActiveProcess(): void {
    if (this.activeProcess && !this.activeProcess.killed) {
      this.activeProcess.kill();
    }
    this.activeProcess = undefined;
  }

  private buildCfgArgs(euCfgPath: string): string[] {
    return euCfgPath ? ['-c', euCfgPath] : [];
  }

  private readMtime(filePath: string): number {
    try {
      return fs.statSync(filePath).mtimeMs;
    } catch {
      return 0;
    }
  }

  private publishErrors(errors: ParsedError[]): void {
    this.diagnostics.clear();
    if (errors.length === 0) return;

    const byFile = new Map<string, vscode.Diagnostic[]>();
    const addDiag = (file: string, diag: vscode.Diagnostic) => {
      const list = byFile.get(file) ?? [];
      list.push(diag);
      byFile.set(file, list);
    };

    for (const err of errors) {
      const lineIdx = Math.max(0, err.line - 1);
      const colIdx = Math.max(0, err.column - 1);
      const range = new vscode.Range(lineIdx, colIdx, lineIdx, colIdx + 1);
      const severity =
        err.severity === 'warning'
          ? vscode.DiagnosticSeverity.Warning
          : vscode.DiagnosticSeverity.Error;

      const label = err.code ? `[${err.code}] ${err.message}` : err.message;
      const diag = new vscode.Diagnostic(range, label, severity);
      diag.source = 'eumt-exerr';
      if (err.code) {
        diag.code = err.code;
      }

      if (err.stack.length > 0) {
        diag.relatedInformation = err.stack.map((frame) => {
          const fRange = new vscode.Range(
            Math.max(0, frame.line - 1),
            Math.max(0, frame.column - 1),
            Math.max(0, frame.line - 1),
            Math.max(0, frame.column)
          );
          const fnText = frame.routine ? ` in ${frame.routine}()` : '';
          return new vscode.DiagnosticRelatedInformation(
            new vscode.Location(vscode.Uri.file(frame.file), fRange),
            `called from ${path.basename(frame.file)}:${frame.line}${fnText}`
          );
        });
      }

      addDiag(err.file, diag);

      // Also mark each call-stack frame so it appears directly in Problems / editor gutter
      for (const frame of err.stack) {
        const fLine = Math.max(0, frame.line - 1);
        const fCol = Math.max(0, frame.column - 1);
        const fnText = frame.routine ? ` in ${frame.routine}()` : '';
        const frameDiag = new vscode.Diagnostic(
          new vscode.Range(fLine, fCol, fLine, fCol + 1),
          `Call stack${fnText}: ${err.message}`,
          vscode.DiagnosticSeverity.Information
        );
        frameDiag.source = 'eumt-exerr';
        addDiag(frame.file, frameDiag);
      }
    }

    for (const [file, diags] of byFile.entries()) {
      this.diagnostics.set(vscode.Uri.file(file), diags);
    }
  }

  private async revealError(err: ParsedError, exErrPath?: string): Promise<void> {
    try {
      const uri = vscode.Uri.file(err.file);
      const doc = await vscode.workspace.openTextDocument(uri);
      const editor = await vscode.window.showTextDocument(doc, { preview: false });
      const pos = new vscode.Position(Math.max(0, err.line - 1), Math.max(0, err.column - 1));
      const range = new vscode.Range(pos, pos);
      editor.selection = new vscode.Selection(pos, pos);
      editor.revealRange(range, vscode.TextEditorRevealType.InCenter);
    } catch {
      // File may be unreachable or virtual; still show notification below
    }

    const actions: string[] = [];
    if (exErrPath && fs.existsSync(exErrPath)) {
      actions.push('Ver ex.err completo');
    }

    const picked = await vscode.window.showErrorMessage(
      `Euphoria MT: ${err.message} (${path.basename(err.file)}:${err.line})`,
      ...actions
    );
    if (picked === 'Ver ex.err completo' && exErrPath) {
      await this.openFile(exErrPath);
    }
  }

  private async openFile(filePath: string): Promise<void> {
    try {
      const doc = await vscode.workspace.openTextDocument(vscode.Uri.file(filePath));
      await vscode.window.showTextDocument(doc, { preview: false });
    } catch (e) {
      const msg = e instanceof Error ? e.message : String(e);
      void vscode.window.showErrorMessage(`Unable to open ${filePath}: ${msg}`);
    }
  }

  async runFile(): Promise<void> {
    const doc = await this.getTargetDocument();
    if (!doc) return;

    const cfg = this.getConfig();
    const filePath = doc.uri.fsPath;
    const cwd = path.dirname(filePath);
    const exErrPath = path.join(cwd, 'ex.err');

    this.stopActiveProcess();

    if (cfg.cleanExErrBeforeRun && fs.existsSync(exErrPath)) {
      try {
        fs.unlinkSync(exErrPath);
      } catch {
        // Ignore cleanup failure; fall back to mtime check
      }
    }
    const prevMtime = this.readMtime(exErrPath);

    const args = ['-batch', ...this.buildCfgArgs(cfg.euCfgPath), filePath];
    this.outputChannel.clear();
    this.outputChannel.show(true);
    this.outputChannel.appendLine(`> ${cfg.euiPath} ${args.join(' ')}`);

    await new Promise<void>((resolve) => {
      let stdout = '';
      let stderr = '';
      const child = spawn(cfg.euiPath, args, { cwd });
      this.activeProcess = child;

      child.stdout.on('data', (chunk: Buffer) => {
        const text = chunk.toString('utf8');
        stdout += text;
        this.outputChannel.append(text);
      });

      child.stderr.on('data', (chunk: Buffer) => {
        const text = chunk.toString('utf8');
        stderr += text;
        this.outputChannel.append(text);
      });

      child.on('error', (err) => {
        this.outputChannel.appendLine(`\n[spawn error] ${err.message}`);
        void vscode.window.showErrorMessage(`Failed to start ${cfg.euiPath}: ${err.message}`);
        if (this.activeProcess === child) this.activeProcess = undefined;
        resolve();
      });

      child.on('close', async (code) => {
        if (this.activeProcess === child) this.activeProcess = undefined;
        this.outputChannel.appendLine(`\n[exit code ${code ?? 'null'}]`);

        const newMtime = this.readMtime(exErrPath);
        const hasNewExErr = newMtime > 0 && newMtime !== prevMtime;

        let exErrErrors: ParsedError[] = [];
        if (hasNewExErr) {
          this.lastExErrPath = exErrPath;
          try {
            const content = fs.readFileSync(exErrPath, 'utf8');
            exErrErrors = parseExErr(content, cwd);
          } catch {
            // Fall back to stdout/stderr parsing below
          }
        }

        const outputErrors = parseEuiOutput(stdout, stderr, cwd);
        const errors = mergeErrors(exErrErrors, outputErrors);

        if (code === 0 && !hasNewExErr && errors.length === 0) {
          this.diagnostics.clear();
          resolve();
          return;
        }

        this.publishErrors(errors);

        if (errors.length > 0 && cfg.autoOpenExErr) {
          const primary = errors.find((e) => e.severity === 'error') ?? errors[0];
          await this.revealError(primary, hasNewExErr ? exErrPath : undefined);
        }

        resolve();
      });
    });
  }

  async runInTerminal(): Promise<void> {
    const doc = await this.getTargetDocument();
    if (!doc) return;

    const cfg = this.getConfig();
    const filePath = doc.uri.fsPath;
    const cwd = path.dirname(filePath);
    const args = [...this.buildCfgArgs(cfg.euCfgPath), filePath];

    if (!this.terminal || this.terminal.exitStatus !== undefined) {
      this.terminal = vscode.window.createTerminal({ name: 'Euphoria MT', cwd });
    }
    this.terminal.show(true);

    const quote = (s: string) => (/\s/.test(s) ? `"${s.replace(/"/g, '\\"')}"` : s);
    this.terminal.sendText(`cd ${quote(cwd)} && ${[cfg.euiPath, ...args].map(quote).join(' ')}`);
  }

  async testFile(): Promise<void> {
    const doc = await this.getTargetDocument();
    if (!doc) return;

    const cfg = this.getConfig();
    const filePath = doc.uri.fsPath;
    const cwd = path.dirname(filePath);
    const args = ['-batch', '-test', '-no-exerr', '-json', ...this.buildCfgArgs(cfg.euCfgPath), filePath];

    this.outputChannel.clear();
    this.outputChannel.show(true);
    this.outputChannel.appendLine(`> ${cfg.euiPath} ${args.join(' ')}`);

    await new Promise<void>((resolve) => {
      let stdout = '';
      let stderr = '';
      const child = spawn(cfg.euiPath, args, { cwd });

      child.stdout.on('data', (chunk: Buffer) => {
        const text = chunk.toString('utf8');
        stdout += text;
        this.outputChannel.append(text);
      });

      child.stderr.on('data', (chunk: Buffer) => {
        const text = chunk.toString('utf8');
        stderr += text;
        this.outputChannel.append(text);
      });

      child.on('error', (err) => {
        this.outputChannel.appendLine(`\n[spawn error] ${err.message}`);
        void vscode.window.showErrorMessage(`Failed to start ${cfg.euiPath}: ${err.message}`);
        resolve();
      });

      child.on('close', async (code) => {
        const errors = parseEuiOutput(stdout, stderr, cwd);
        this.publishErrors(errors);

        if (code === 0 && errors.length === 0) {
          this.outputChannel.appendLine('\n[syntax check OK]');
          void vscode.window.showInformationMessage(`Syntax OK: ${path.basename(filePath)}`);
        } else if (errors.length > 0 && cfg.autoOpenExErr) {
          const primary = errors.find((e) => e.severity === 'error') ?? errors[0];
          await this.revealError(primary);
        }
        resolve();
      });
    });
  }

  async translateFile(): Promise<void> {
    const doc = await this.getTargetDocument();
    if (!doc) return;

    const cfg = this.getConfig();
    const filePath = doc.uri.fsPath;
    const cwd = path.dirname(filePath);
    const args = [...this.buildCfgArgs(cfg.euCfgPath), filePath];

    this.outputChannel.clear();
    this.outputChannel.show(true);
    this.outputChannel.appendLine(`> ${cfg.eucPath} ${args.join(' ')}`);

    await new Promise<void>((resolve) => {
      let stdout = '';
      let stderr = '';
      const child = spawn(cfg.eucPath, args, { cwd });

      child.stdout.on('data', (chunk: Buffer) => {
        const text = chunk.toString('utf8');
        stdout += text;
        this.outputChannel.append(text);
      });

      child.stderr.on('data', (chunk: Buffer) => {
        const text = chunk.toString('utf8');
        stderr += text;
        this.outputChannel.append(text);
      });

      child.on('error', (err) => {
        this.outputChannel.appendLine(`\n[spawn error] ${err.message}`);
        void vscode.window.showErrorMessage(`Failed to start ${cfg.eucPath}: ${err.message}`);
        resolve();
      });

      child.on('close', async (code) => {
        this.outputChannel.appendLine(`\n[exit code ${code ?? 'null'}]`);
        if (code !== 0) {
          const errors = parseEuiOutput(stdout, stderr, cwd);
          this.publishErrors(errors);
          if (errors.length > 0 && cfg.autoOpenExErr) {
            await this.revealError(errors[0]);
          }
        } else {
          this.diagnostics.clear();
          void vscode.window.showInformationMessage(`Translated OK: ${path.basename(filePath)}`);
        }
        resolve();
      });
    });
  }

  async openLastExErr(): Promise<void> {
    const candidates: string[] = [];
    if (this.lastExErrPath) candidates.push(this.lastExErrPath);

    const active = vscode.window.activeTextEditor?.document;
    if (active && !active.isUntitled) {
      candidates.push(path.join(path.dirname(active.uri.fsPath), 'ex.err'));
    }

    for (const folder of vscode.workspace.workspaceFolders ?? []) {
      candidates.push(path.join(folder.uri.fsPath, 'ex.err'));
    }

    const found = candidates.find((p) => fs.existsSync(p));
    if (!found) {
      void vscode.window.showInformationMessage('No ex.err file found.');
      return;
    }

    this.lastExErrPath = found;
    await this.openFile(found);
  }
}

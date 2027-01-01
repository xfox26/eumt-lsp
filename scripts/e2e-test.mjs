#!/usr/bin/env node
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';

const repoRoot = path.resolve(import.meta.dirname, '..');
const targetBin = process.argv[2] || '';
const logPath = '/tmp/eumt_e2e_test.log';

const cmd = targetBin ? targetBin : 'eui';
const args = targetBin
  ? ['--stdio', '--log', logPath]
  : ['-batch', '-c', path.join(repoRoot, 'eu.cfg'), path.join(repoRoot, 'src', 'main.ex'), '--stdio', '--log', logPath];

const tmpDir = '/tmp/eumt_p5_e2e';
fs.rmSync(tmpDir, { recursive: true, force: true });
fs.mkdirSync(tmpDir, { recursive: true });
fs.rmSync(logPath, { force: true });

fs.writeFileSync(path.join(tmpDir, 'eu.cfg'), '-i lib\n');
fs.mkdirSync(path.join(tmpDir, 'lib'), { recursive: true });
fs.writeFileSync(
  path.join(tmpDir, 'lib', 'mathx.e'),
  'namespace mathx\n--** Triple a value.\npublic function triple(atom x, atom offset = 0)\n\treturn x * 3 + offset\nend function\ninteger secret = 1\n'
);

const mainText = [
  'include mathx.e as mx',
  'public procedure run_demo(integer count)',
  '\tatom res = mx:triple(find(1, {1, 2}), )',
  '\t? mx:',
  '\t? length(res)',
  'end procedure',
  ''
].join('\n');
const mainPath = path.join(tmpDir, 'main.ex');
fs.writeFileSync(mainPath, mainText);

const cleanText = 'include mathx.e as mx\n? mx:triple(2, 1)\n';
const cleanPath = path.join(tmpDir, 'clean.ex');
fs.writeFileSync(cleanPath, cleanText);

const badText = 'procedure broken()\n\tinteger x =\nend procedure\n';
const badPath = path.join(tmpDir, 'bad.ex');
fs.writeFileSync(badPath, badText);

const eupText = [
  '<%@ include "lib/mathx.e" %>',
  '<p>outside html</p>',
  '<% include mathx.e as mx %>',
  '<span><%= mx:triple(2) %></span>',
  '<div><%= len %></div>',
  ''
].join('\n');
const eupPath = path.join(tmpDir, 'page.eup');
fs.writeFileSync(eupPath, eupText);

function frame(obj) {
  const buf = Buffer.from(JSON.stringify(obj), 'utf8');
  return Buffer.concat([Buffer.from(`Content-Length: ${buf.length}\r\n\r\n`, 'ascii'), buf]);
}

console.log(`Running E2E against: ${cmd} ${args.join(' ')}`);
const startMs = Date.now();
const proc = spawn(cmd, args, { cwd: repoRoot });

let buf = Buffer.alloc(0);
let stderr = '';
const received = [];

function drain() {
  while (true) {
    const sep = buf.indexOf('\r\n\r\n');
    if (sep < 0) return;
    const hdr = buf.slice(0, sep).toString('ascii');
    const m = /Content-Length:\s*(\d+)/i.exec(hdr);
    assert.ok(m, `Missing Content-Length in header: ${hdr}`);
    const len = Number(m[1]);
    if (buf.length < sep + 4 + len) return;
    const payload = buf.slice(sep + 4, sep + 4 + len).toString('utf8');
    buf = buf.slice(sep + 4 + len);
    received.push(JSON.parse(payload));
  }
}

proc.stdout.on('data', (d) => {
  buf = Buffer.concat([buf, d]);
  drain();
});
proc.stderr.on('data', (d) => {
  stderr += d.toString('utf8');
});

const send = (obj) => proc.stdin.write(frame(obj));

send({ jsonrpc: '2.0', id: 1, method: 'initialize', params: { rootUri: `file://${tmpDir}` } });
send({ jsonrpc: '2.0', method: 'initialized', params: {} });
send({ jsonrpc: '2.0', method: 'textDocument/didOpen', params: { textDocument: { uri: `file://${mainPath}`, languageId: 'euphoriamt', version: 1, text: mainText } } });
send({ jsonrpc: '2.0', method: 'textDocument/didOpen', params: { textDocument: { uri: `file://${cleanPath}`, languageId: 'euphoriamt', version: 1, text: cleanText } } });
send({ jsonrpc: '2.0', method: 'textDocument/didOpen', params: { textDocument: { uri: `file://${badPath}`, languageId: 'euphoriamt', version: 1, text: badText } } });
send({ jsonrpc: '2.0', method: 'textDocument/didOpen', params: { textDocument: { uri: `file://${eupPath}`, languageId: 'euphoriamt-eup', version: 1, text: eupText } } });

// Namespace completion (`mx:`) -> must show `triple`, hide `secret`
send({ jsonrpc: '2.0', id: 2, method: 'textDocument/completion', params: { textDocument: { uri: `file://${mainPath}` }, position: { line: 3, character: 6 } } });
// Built-in + local completion
send({ jsonrpc: '2.0', id: 3, method: 'textDocument/completion', params: { textDocument: { uri: `file://${mainPath}` }, position: { line: 2, character: 1 } } });
// .eup HTML outside tag -> empty completion
send({ jsonrpc: '2.0', id: 4, method: 'textDocument/completion', params: { textDocument: { uri: `file://${eupPath}` }, position: { line: 1, character: 5 } } });
// .eup inside `<%= len %>` -> suggests `length`
send({ jsonrpc: '2.0', id: 5, method: 'textDocument/completion', params: { textDocument: { uri: `file://${eupPath}` }, position: { line: 4, character: 12 } } });
// SignatureHelp nested call: `mx:triple(find(1, {1, 2}), |)` -> activeParameter = 1
send({ jsonrpc: '2.0', id: 6, method: 'textDocument/signatureHelp', params: { textDocument: { uri: `file://${mainPath}` }, position: { line: 2, character: 39 } } });
// Hover on `mx:triple` -> docblock
send({ jsonrpc: '2.0', id: 7, method: 'textDocument/hover', params: { textDocument: { uri: `file://${mainPath}` }, position: { line: 2, character: 15 } } });
// Definition on `mx:triple` -> lib/mathx.e line 2
send({ jsonrpc: '2.0', id: 8, method: 'textDocument/definition', params: { textDocument: { uri: `file://${mainPath}` }, position: { line: 2, character: 15 } } });
// Definition on `include mathx.e` -> lib/mathx.e line 0
send({ jsonrpc: '2.0', id: 9, method: 'textDocument/definition', params: { textDocument: { uri: `file://${mainPath}` }, position: { line: 0, character: 10 } } });
// DocumentSymbol
send({ jsonrpc: '2.0', id: 10, method: 'textDocument/documentSymbol', params: { textDocument: { uri: `file://${mainPath}` } } });

// Shutdown joins background workers cleanly
send({ jsonrpc: '2.0', id: 99, method: 'shutdown', params: null });
send({ jsonrpc: '2.0', method: 'exit', params: null });
proc.stdin.end();

proc.on('close', (code) => {
  const elapsed = Date.now() - startMs;
  const byId = (id) => received.find((m) => m.id === id);
  const diags = received.filter((m) => m.method === 'textDocument/publishDiagnostics');

  assert.equal(code, 0, `Expected exit 0, got ${code}. stderr=${stderr}`);
  assert.equal(stderr.length, 0, `Unexpected stderr output: ${stderr}`);
  assert.equal(byId(1).result.serverInfo.name, 'eumt-lsp');

  const r2 = byId(2).result;
  assert.ok(r2.some((i) => i.label === 'triple'), 'ns completion missing triple');
  assert.ok(!r2.some((i) => i.label === 'secret'), 'ns completion leaked private secret');

  const r3 = byId(3).result;
  assert.ok(r3.some((i) => i.label === 'count'), 'local completion missing param count');
  assert.ok(r3.some((i) => i.label === 'length'), 'completion missing builtin length');

  assert.equal(byId(4).result.length, 0, '.eup HTML region should not emit Euphoria completions');
  assert.ok(byId(5).result.some((i) => i.label === 'length'), '.eup code region missing length');

  const r6 = byId(6).result;
  assert.equal(r6.signatures[0].label, 'public function triple(atom x, atom offset = 0)');
  assert.equal(r6.activeParameter, 1);

  assert.ok(byId(7).result.contents.value.includes('Triple a value.'));
  assert.ok(byId(8).result.uri.endsWith('/lib/mathx.e'));
  assert.equal(byId(8).result.range.start.line, 2);
  assert.ok(byId(9).result.uri.endsWith('/lib/mathx.e'));
  assert.equal(byId(9).result.range.start.line, 0);
  assert.equal(byId(10).result[0].name, 'run_demo');

  const cleanDiag = diags.find((d) => d.params.uri.endsWith('/clean.ex'));
  assert.ok(cleanDiag, 'missing clean.ex diagnostic notification');
  assert.equal(cleanDiag.params.diagnostics.length, 0, `clean.ex should have 0 diags, got ${JSON.stringify(cleanDiag.params.diagnostics)}`);

  const badDiag = diags.find((d) => d.params.uri.endsWith('/bad.ex'));
  assert.ok(badDiag && badDiag.params.diagnostics.length > 0, 'missing bad.ex error diagnostic');
  assert.equal(badDiag.params.diagnostics[0].code, '0135');

  // Verify NO ex.err leaked into repo root or tmpDir
  assert.equal(fs.existsSync(path.join(repoRoot, 'ex.err')), false, 'ex.err leaked into repo root!');
  assert.equal(fs.existsSync(path.join(tmpDir, 'ex.err')), false, 'ex.err leaked into workspace!');

  console.log(`E2E PASSED in ${elapsed} ms (msgs=${received.length}, diags=${diags.length}, stderr=0, no ex.err leak)`);
  if (fs.existsSync(logPath)) {
    console.log(fs.readFileSync(logPath, 'utf8').trim());
    fs.rmSync(logPath, { force: true });
  }
  fs.rmSync(tmpDir, { recursive: true, force: true });
});

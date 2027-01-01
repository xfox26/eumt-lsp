import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const vsctm = require('vscode-textmate');
const oniguruma = require('vscode-oniguruma');

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, '..');

function loadJson(relPath) {
  const fullPath = path.join(rootDir, relPath);
  const raw = fs.readFileSync(fullPath, 'utf8');
  return JSON.parse(raw);
}

// 1. Validate all JSON files parse cleanly
const jsonFiles = [
  'package.json',
  'tsconfig.json',
  'language-configuration.json',
  'language-configuration-eup.json',
  'syntaxes/euphoriamt.tmLanguage.json',
  'syntaxes/euphoriamt-eup.tmLanguage.json',
  'syntaxes/euphoriamt-eup.injection.tmLanguage.json',
  'snippets/euphoriamt.code-snippets'
];

for (const file of jsonFiles) {
  loadJson(file);
  console.log(`JSON OK: ${file}`);
}

const euGrammar = loadJson('syntaxes/euphoriamt.tmLanguage.json');
const eupGrammar = loadJson('syntaxes/euphoriamt-eup.tmLanguage.json');
const eupInjGrammar = loadJson('syntaxes/euphoriamt-eup.injection.tmLanguage.json');

// 2. Cross-check keywords, types, and builtins using `eui --dump-builtins` ([UP-IMP-002])
let manifest = null;
try {
  const dumpRaw = execFileSync('eui', ['--dump-builtins'], { encoding: 'utf8' });
  manifest = JSON.parse(dumpRaw);
} catch {
  // Fallback if running with an older runtime without --dump-builtins
}

if (manifest) {
  const keywords = [...manifest.keywords, ...(manifest.contextual_keywords || [])];
  const types = manifest.types.map(t => t.name);
  const builtins = manifest.builtins.map(b => b.name);

  const grammarKeywordsText = JSON.stringify(euGrammar.repository.keywords) + ' ' +
    JSON.stringify(euGrammar.repository.declarations) + ' ' +
    JSON.stringify(euGrammar.repository['namespace-directive']);
  const grammarTypesText = euGrammar.repository.types.match;
  const grammarBuiltinsText = euGrammar.repository.builtins.match;

  const missingKw = keywords.filter(k => !new RegExp(`\\b${k}\\b`).test(grammarKeywordsText));
  const missingTypes = types.filter(t => !new RegExp(`\\b${t}\\b`).test(grammarTypesText));
  const missingBuiltins = builtins.filter(b => !new RegExp(`\\b${b}\\b`).test(grammarBuiltinsText));

  const forbiddenKw = ['try', 'catch', 'finally', 'throw'].filter(k =>
    new RegExp(`\\b${k}\\b`).test(grammarKeywordsText)
  );

  console.log(`eui --dump-builtins check (${manifest.tag}): ${manifest.keywords.length} keywords + ${(manifest.contextual_keywords || []).length} contextual, ${types.length} types, ${builtins.length} builtins`);
  if (missingKw.length || missingTypes.length || missingBuiltins.length || forbiddenKw.length) {
    console.error({ missingKw, missingTypes, missingBuiltins, forbiddenKw });
    process.exit(1);
  }
  console.log('eui --dump-builtins parity: OK (0 missing, 0 forbidden)');
}

// 3. Load Oniguruma WASM and tokenize real + edge-case samples
const wasmBin = fs.readFileSync(require.resolve('vscode-oniguruma/release/onig.wasm')).buffer;
await oniguruma.loadWASM(wasmBin);

const onigLib = Promise.resolve({
  createOnigScanner(patterns) {
    return new oniguruma.OnigScanner(patterns);
  },
  createOnigString(s) {
    return new oniguruma.OnigString(s);
  }
});

// Minimal stub for text.html.basic so we can validate our .eup rules standalone
const htmlStub = {
  scopeName: 'text.html.basic',
  patterns: [
    { name: 'comment.block.html', begin: '<!--', end: '-->' },
    {
      name: 'meta.tag.any.html',
      begin: '<[a-zA-Z][a-zA-Z0-9-]*',
      end: '/?>',
      patterns: [
        { name: 'string.quoted.double.html', begin: '"', end: '"' }
      ]
    }
  ]
};

const registry = new vsctm.Registry({
  onigLib,
  loadGrammar: async (scopeName) => {
    if (scopeName === 'source.euphoriamt') return euGrammar;
    if (scopeName === 'text.html.eup') return eupGrammar;
    if (scopeName === 'text.html.eup.injection') return eupInjGrammar;
    if (scopeName === 'text.html.basic') return htmlStub;
    return null;
  },
  getInjections: (scopeName) => {
    if (scopeName === 'text.html.eup') return ['text.html.eup.injection'];
    return [];
  }
});

function tokenizeLines(grammar, text) {
  let ruleStack = vsctm.INITIAL;
  const result = [];
  for (const line of text.split(/\r?\n/)) {
    const r = grammar.tokenizeLine(line, ruleStack);
    ruleStack = r.ruleStack;
    result.push({
      line,
      tokens: r.tokens.map(t => ({
        text: line.slice(t.startIndex, t.endIndex),
        scopes: t.scopes
      }))
    });
  }
  return result;
}

function assertScope(tokenized, substr, expectedScope, label) {
  for (const row of tokenized) {
    for (const tok of row.tokens) {
      if (tok.text.includes(substr) && tok.scopes.some(s => s.includes(expectedScope))) {
        return;
      }
    }
  }
  console.error(`ASSERT FAILED [${label}]: expected "${substr}" to have scope containing "${expectedScope}"`);
  console.error(JSON.stringify(tokenized.filter(r => r.line.includes(substr)), null, 2));
  process.exit(1);
}

const gEu = await registry.loadGrammar('source.euphoriamt');
const gEup = await registry.loadGrammar('text.html.eup');

const euSample = `#!/usr/bin/env eui
namespace demo
include std/try.e as t
--** Documentation comment
/* outer /* nested */ still comment */
public constant HEX1 = #1A2B_3C, HEX2 = 0xFF, BIN1 = 0b1010_0101, OCT1 = 0t755, DEC1 = 0d42
sequence s = """multi
line"""
sequence r = \`raw\\n\`
sequence h = x"DEAD BEEF"
sequence b = b"0101 1010"
integer ch = 'a'
public function greet(sequence name = "world")
\tsequence res = t:try_call(routine_id("helper"), {name})
\tif length(res) = 2 then
\t\treturn res[2]
\tend if
\treturn ""
end function
`;

const euTok = tokenizeLines(gEu, euSample);
assertScope(euTok, 'namespace', 'keyword.other.namespace', 'eu-namespace');
assertScope(euTok, 'demo', 'entity.name.namespace', 'eu-namespace-name');
assertScope(euTok, 'std/try.e', 'string.unquoted.include-path', 'eu-include-path');
assertScope(euTok, 'as', 'keyword.control.import.as', 'eu-include-as');
assertScope(euTok, 'Documentation comment', 'comment.line.double-dash.documentation', 'eu-docblock');
assertScope(euTok, 'still comment', 'comment.block.euphoriamt', 'eu-nested-block-comment');
assertScope(euTok, '#1A2B_3C', 'constant.numeric.hex', 'eu-hex-hash');
assertScope(euTok, '0xFF', 'constant.numeric.hex', 'eu-hex-0x');
assertScope(euTok, '0b1010_0101', 'constant.numeric.binary', 'eu-bin');
assertScope(euTok, '0t755', 'constant.numeric.octal', 'eu-oct');
assertScope(euTok, '0d42', 'constant.numeric.decimal', 'eu-dec');
assertScope(euTok, 'line', 'string.quoted.triple.raw', 'eu-raw-triple');
assertScope(euTok, 'DEAD', 'string.quoted.double.hex', 'eu-hex-str-1');
assertScope(euTok, 'BEEF', 'string.quoted.double.hex', 'eu-hex-str-2');
assertScope(euTok, '0101', 'string.quoted.double.binary', 'eu-bin-str-1');
assertScope(euTok, '1010', 'string.quoted.double.binary', 'eu-bin-str-2');
assertScope(euTok, 'greet', 'entity.name.function', 'eu-func-decl');
assertScope(euTok, 't', 'entity.name.namespace', 'eu-ns-prefix');
assertScope(euTok, 'try_call', 'entity.name.function.call', 'eu-ns-call');
assertScope(euTok, 'length', 'support.function.builtin', 'eu-builtin');
console.log('Euphoria MT edge-case tokenization: OK');

// Real std/try.e
const tryPath = '/home/doug/threadEU/include/std/try.e';
if (fs.existsSync(tryPath)) {
  const tryTok = tokenizeLines(gEu, fs.readFileSync(tryPath, 'utf8'));
  assertScope(tryTok, 'try_call', 'entity.name.function', 'real-try-call');
  assertScope(tryTok, 'thread_create', 'entity.name.function.call', 'real-thread-create');
  console.log(`Real file OK: ${tryPath} (${tryTok.length} lines)`);
}

// .eup edge cases (real eu-web tags + <%--comment%>)
const eupSample = `<%@ include "partials/header.eup" %>
<%-- template comment inside normal Euphoria tag %>
<%
\tsequence name = req_query("name", "Visitor")
%>
<h1>Hello, <%= name %>!</h1>
<div><%== raw_html %></div>
<a href="<%= url %>">link</a>
`;

const eupTok = tokenizeLines(gEup, eupSample);
assertScope(eupTok, 'partials/header.eup', 'meta.embedded.directive.euphoriamt-eup', 'eup-directive');
assertScope(eupTok, 'template comment', 'comment.line.double-dash.euphoriamt', 'eup-comment');
assertScope(eupTok, 'req_query', 'entity.name.function.call.euphoriamt', 'eup-block-code');
assertScope(eupTok, 'name', 'meta.embedded.expression.escaped.euphoriamt-eup', 'eup-escaped');
assertScope(eupTok, 'raw_html', 'meta.embedded.expression.raw.euphoriamt-eup', 'eup-raw');
console.log('EUP edge-case tokenization: OK');

// Real eu-web index.eup
const eupRealPath = '/home/doug/eu-web/demo/ext/web/simple-server/pages/index.eup';
if (fs.existsSync(eupRealPath)) {
  const realEupTok = tokenizeLines(gEup, fs.readFileSync(eupRealPath, 'utf8'));
  assertScope(realEupTok, 'partials/header.eup', 'meta.embedded.directive.euphoriamt-eup', 'real-eup-directive');
  assertScope(realEupTok, 'app_inc', 'entity.name.function.call.euphoriamt', 'real-eup-code');
  assertScope(realEupTok, 'visits', 'meta.embedded.expression.escaped.euphoriamt-eup', 'real-eup-escaped');
  console.log(`Real file OK: ${eupRealPath} (${realEupTok.length} lines)`);
}

// Assert HTML attribute embedding works via injection grammar
const hrefLine = eupTok.find(r => r.line.includes('href='));
const hrefEmbedded = hrefLine.tokens.some(t => t.text.includes('url') && t.scopes.some(s => s.includes('meta.embedded')));
if (!hrefEmbedded) {
  console.error('ASSERT FAILED [eup-attr-embed]: <%= url %> inside HTML double-quoted attribute was NOT embedded.');
  console.error(JSON.stringify(hrefLine, null, 2));
  process.exit(1);
}
console.log('HTML attribute embedding (injection grammar): OK');

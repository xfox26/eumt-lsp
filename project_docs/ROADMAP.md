# ROADMAP — `eumt-lsp`

Plano incremental baseado em [SPEC_INITIAL.md](SPEC_INITIAL.md).

## Fase 0 — Preparação e Alinhamento
- [x] Ler especificação inicial (`D:\prompt_inicial_eumt_lsp_vscode.md`) e copiar para `project_docs/SPEC_INITIAL.md`
- [x] Inspecionar ambiente local (`eui`, `euc`, `ext/`, `node`/`npm`, `gh`)
- [x] Verificar consistência da spec contra `threadEU/source/keylist.e`, `scanner.e` e `eu-web/include/ext/web/compiler.e`
- [x] Criar repositório GitHub `xfox26/eumt-lsp` e configurar `origin`
- [x] Criar `AGENTS.md` (+ symlinks `CLAUDE.md`, `GEMINI.md`), `LICENSE` (MIT) e documentação de controle em `project_docs/`
- [x] Instalar Node.js LTS via `nvm` (`[ADR-007]`)
- [x] Confirmar todos os pontos em aberto (`[ADR-003]`, `[ADR-005]`–`[ADR-009]`)

## Fase 1 — Gramáticas TextMate + Extensão Base (`editors/vscode/`)
- [x] `package.json`, `tsconfig.json`, `language-configuration.json`, `language-configuration-eup.json`, `.vscodeignore`, `README.md`, `LICENSE`
- [x] `syntaxes/euphoriamt.tmLanguage.json` (`source.euphoriamt` — paridade 100% com `keylist.e`: 44 keywords, 4 tipos, 95 built-ins)
- [x] `syntaxes/euphoriamt-eup.tmLanguage.json` (`text.html.eup`) + `syntaxes/euphoriamt-eup.injection.tmLanguage.json` (suporte a `<%= ... %>` dentro de atributos HTML)
- [x] `snippets/euphoriamt.code-snippets` (`proc`, `func`, `type`, `try` via `std/try.e`, `thread`, `chan`, `eup`, `eup=`, `eup==`, `eupinc`)
- [x] Validar JSON e tokenização real via Oniguruma (`scripts/validate-grammars.mjs` contra `std/try.e`, `eu-web/.../index.eup` e casos de borda)

## Fase 2 — Runner + Parser de `ex.err` (`editors/vscode/`)
- [x] `src/runner.ts` (`eui -batch`, terminal integrado, `eui -test`, `euc`, abrir último `ex.err`, `DiagnosticCollection("eumt-exerr")`, salto automático ao erro)
- [x] `src/exerr.ts` (parser puro Windows `C:\`/`C:/` + UNC + Linux `/` + relativos + `<NNNN>::` + caret coluna + call stack)
- [x] `src/extension.ts` (registro dos 5 comandos e disposables; pronto para cliente LSP na Fase 4)
- [x] `test/exerr.test.ts` (7/7 testes cobrindo `ex.err` real Linux/threadEU, `eui -test`, Windows `C:\`, `D:/`, relativos e warnings)
- [x] Criar `project_docs/UPSTREAM_FEEDBACK.md` para rastrear bugs e melhorias upstream (`threaded_euphoria` core + libs do bundle)

## Fase 3 — Core `eumt-lsp` (Transporte JSON-RPC + Lexer/Parser + `eu.cfg`)
- [x] `eu.cfg` e `src/main.ex` (`--stdio`, `--log`, `--cfg`, `--version`, ciclo LSP completo)
- [x] `src/json_adapter.e` (wrapper modular sobre `ext/json/json.e` Layer 2 typed, zero `std/map.e`, `[ADR-003]`)
- [x] `src/rpc.e` (I/O binário estrito `Content-Length` em bytes, `\r\n\r\n`, `_setmode` no Windows, JSON-RPC 2.0)
- [x] `src/uri.e` (`file:///` ↔ path nativo Windows `C:\`/UNC e Linux `/`, RFC 3986 percent-encoding)
- [x] `src/config.e` (`eu.cfg`, `EUINC`, seções `[all]`/`[interpret]`/`[translate]`/`[windows]`/`[unix]`/`[linux]`, `resolve_include`)
- [x] `src/eup_virtual.e` (máscara `.eup` 1:1 preservando linha/coluna; `<%`, `<%=`, `<%==`, `<%@ include %>`)
- [x] `src/lexer.e` e `src/parser.e` (literais completos, comentários aninhados, docblocks `--**`, namespaces, includes, parâmetros com default, variáveis locais e recuperação em código incompleto)
- [x] `src/builtins_db.e` (99 entradas: 4 tipos + 95 built-ins com paridade total ao `threadEU/source/keylist.e`)
- [x] Suíte `tests/` (`test_rpc.ex`, `test_lexer_parser.ex`, `test_eup_virtual.ex`) — **3/3 passando em `eutest`** + smoke test real stdio JSON-RPC

## Fase 4 — Provedores LSP + Indexação Multi-Thread
- [x] `src/workspace_index.e` (worker OS thread via `std/thread.e` + channel com sequências puras, zero `std/map.e`)
- [x] `src/providers/common.e` (extração de palavra/`ns:`, `active_routine_at`, resolução `public include` 1 nível)
- [x] `src/providers/completion.e` (built-ins + keywords + locals + imports + `ns:` + guard `.eup`)
- [x] `src/providers/signature.e` (`signatureHelp` com chamadas aninhadas e `activeParameter`)
- [x] `src/providers/hover.e` (assinatura `euphoriamt` + docblock `--**` + arquivo de origem)
- [x] `src/providers/navigation.e` (`definition` em símbolos/includes/`.eup`, `references`, `documentSymbol`)
- [x] `src/providers/diagnostics.e` (`eui -batch -test` em worker thread isolado em temp dir + mutex no `stdout`)
- [x] Integrar `vscode-languageclient` em `editors/vscode/src/extension.ts` (com fallback `lspPath` → `bin/` → `eui src/main.ex`)
- [x] Validar `eutest` (**4/4**), teste E2E real `stdio` (9 mensagens + `publishDiagnostics` assíncrono, 144 arquivos indexados) e `editors/vscode` (`compile`, `test`, `validate`)

## Fase 5 — Empacotamento e Testes End-to-End
- [x] `scripts/build-lsp.sh` (`euc` Linux x64 864 KB + cross-compile Windows x64 1,5 MB, `-j2`, `USE_CCACHE=1`, staging `libeujson.so`/`eujson.dll`)
- [x] `scripts/build-vsix.sh` (compile + test + validate + `vsce package` → `build/eumt-vscode.vsix` 964 KB, 250 arquivos)
- [x] `scripts/e2e-test.mjs` — validado contra `build/linux-x64/eumt-lsp` (**674 ms**), `editors/vscode/bin/eumt-lsp` (**698 ms**) e `eui src/main.ex` (**1.655 ms**) — **todos exit 0, stderr 0, zero vazamento `ex.err`**
- [x] Smoke test real Windows x64 (`build/windows-x64/eumt-lsp.exe`) — `--version` e handshake `stdio` JSON-RPC (`_setmode` binário OK, **exit 0, stderr 0**)
- [x] Rodada de melhorias upstream (`UPSTREAM_FEEDBACK.md`: `[UP-IMP-001]`–`[UP-IMP-008]` **todos corrigidos**) e adoção das APIs oficiais no `eumt-lsp`
  - [x] `src/rpc.e`: `std/io.e:set_binary_mode(STDIN/STDOUT)` (removido `open_dll("msvcrt.dll")`)
  - [x] `src/eup_virtual.e`: reutilizando `ext/web/compiler.e:web_tokenize_eup()` (identificado `[UP-BUG-001]` para `<%-- comment %>` em 1 linha)
  - [x] `src/providers/diagnostics.e`: `eui -batch -test -no-exerr -json -c <cfg>` + parse JSON Lines (removido temp dir isolado!)
  - [x] `src/main.ex`: inferência automática de `eui_dir` via `--eui` / `PATH` (`[INS-014]`)
  - [x] `scripts/build-lsp.sh`: `-con -arch X86_64` idempotentes + `lib/` ao lado do binário (`<exe_dir>/lib/`)
  - [x] `editors/vscode/scripts/validate-grammars.mjs`: paridade via `eui --dump-builtins`
  - [x] `editors/vscode/src/exerr.ts` + `runner.ts`: suporte a `-json` (`parseJsonDiagnostics`) e `-no-exerr -json` em `testFile()`
- [x] `[UP-BUG-001]` descartado (falso positivo — comportamento documentado em `eu-web/docs/ext/web/ARCHITECTURE.md` §6.1–6.2; zero bugs/melhorias upstream pendentes!)

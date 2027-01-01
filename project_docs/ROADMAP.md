# ROADMAP — `eumt-lsp`

Plano incremental baseado em [SPEC_INITIAL.md](SPEC_INITIAL.md).

## Fase 0 — Preparação e Alinhamento
- [x] Ler especificação inicial (`D:\prompt_inicial_eumt_lsp_vscode.md`) e copiar para `project_docs/SPEC_INITIAL.md`
- [x] Inspecionar ambiente local (`eui`, `euc`, `ext/`, `node`/`npm`, `gh`)
- [x] Verificar consistência da spec contra `threadEU/source/keylist.e` e `eu-web/include/ext/web/compiler.e`
- [x] Criar repositório GitHub `xfox26/eumt-lsp` e configurar `origin`
- [x] Criar `AGENTS.md` (+ symlinks `CLAUDE.md`, `GEMINI.md`) e documentação de controle em `project_docs/`
- [ ] Confirmar pontos em aberto (`STATE.json` → `open_questions`) com o usuário

## Fase 1 — Gramáticas TextMate + Extensão Base (`eumt-vscode/`)
- [ ] `package.json`, `tsconfig.json`, `language-configuration.json`
- [ ] `syntaxes/euphoriamt.tmLanguage.json` (`source.euphoriamt`)
- [ ] `syntaxes/euphoriamt-eup.tmLanguage.json` (`text.html.eup`)
- [ ] `snippets/euphoriamt.code-snippets`
- [ ] Validar highlight em arquivos reais (`.e`, `.ex` com threads/`std/try.e`, `.eup` do `eu-web`)

## Fase 2 — Runner + Parser de `ex.err` (`eumt-vscode/`)
- [ ] `src/runner.ts` (`eui`, terminal integrado, `eui -test`, `euc`, abrir último `ex.err`)
- [ ] `src/exerr.ts` (parser Windows + Linux + call stack + `DiagnosticCollection("eumt-exerr")` + salto automático)
- [ ] Testes unitários com exemplos reais de `ex.err` (Windows `C:\`, Linux `/`, include com múltiplos níveis)

## Fase 3 — Core `eumt-lsp` (Transporte JSON-RPC + Lexer/Parser + `eu.cfg`)
- [ ] `eumt-lsp/eu.cfg` e `src/main.ex` (`--stdio`, `--log`, `--version`)
- [ ] `src/rpc.e` (I/O binário estrito `Content-Length` em bytes, `\r\n\r\n`, JSON-RPC 2.0)
- [ ] `src/uri.e` (`file:///` ↔ path nativo Windows e Linux)
- [ ] `src/config.e` (`eu.cfg`, `EUINC`, seções `[all]`/`[interpret]`/`[translate]`/`[windows]`/`[unix]`/`[linux]`)
- [ ] `src/eup_virtual.e` (máscara de blocos `.eup` preservando linha/coluna exatas)
- [ ] `src/lexer.e` e `src/parser.e` (símbolos, parâmetros com default, namespaces, includes, docblocks `--**`)
- [ ] `src/builtins_db.e` (catálogo gerado/baseado em `threadEU/source/keylist.e` + docs)
- [ ] Suíte `eumt-lsp/tests/` (`test_rpc.ex`, `test_lexer_parser.ex`, `test_eup_virtual.ex`)

## Fase 4 — Provedores LSP + Indexação Multi-Thread
- [ ] `src/workspace_index.e` (worker thread dedicada + snapshot seguro via channel/`shared_freeze()`)
- [ ] `src/providers/completion.e` (built-ins + includes + namespaces `:` + local)
- [ ] `src/providers/signature.e` (`signatureHelp` com chamadas aninhadas e `activeParameter`)
- [ ] `src/providers/hover.e` (assinatura + docblock `--**` + arquivo de origem)
- [ ] `src/providers/navigation.e` (`definition`, `references`, `documentSymbol`)
- [ ] `src/providers/diagnostics.e` (`eui -test` em thread separada com debounce/timeout)
- [ ] Integrar cliente LSP em `eumt-vscode/src/extension.ts`

## Fase 5 — Empacotamento e Testes End-to-End
- [ ] Scripts de build para compilar `eumt-lsp` via `euc` (Windows + Linux, `-j2`, `USE_CCACHE=1`)
- [ ] Empacotar extensão `.vsix` via `vsce`
- [ ] Teste end-to-end: projeto com `eu.cfg`, autocomplete (built-in + include + local + `.eup`), signature help, `F12`, `F5` com captura de `ex.err` abrindo arquivo incluído

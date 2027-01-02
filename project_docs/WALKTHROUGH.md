# WALKTHROUGH — Registro Cronológico de Sessões e Validações

## 2027-01-01 — Fase 0: Preparação do Repositório e Alinhamento
- **Objetivo:** Ler o prompt inicial em `D:\prompt_inicial_eumt_lsp_vscode.md`, criar o repositório GitHub `xfox26/eumt-lsp`, estruturar `project_docs/` para coordenação entre agentes de IA e levantar dúvidas/riscos antes de iniciar a implementação.
- **Ações realizadas:**
  1. Leitura integral de `/mnt/d/prompt_inicial_eumt_lsp_vscode.md` (187 linhas) e cópia para `project_docs/SPEC_INITIAL.md`.
  2. Verificação de ambiente:
     - `eui` / `euc` instalados em `/home/doug/.local/bin/` (`Threaded Euphoria Interpreter v4.2.0-threaded.11 release`, `7c2fce3`, 2026-12-29).
     - `ext/` no bundle contém `audio`, `crypto`, `eulibcurl`, `image`, `json`, `lvgl`, `mqtt`, `sqlite`, `web`.
     - `gh` autenticado como `xfox26`.
     - `node`/`npm` ausentes no WSL2 e em `C:\Program Files\nodejs` (`[RISK-001]`).
  3. Verificação cruzada com os repositórios irmãos:
     - `/home/doug/eu-web/include/ext/web/compiler.e` → identificadas tags reais `<%`, `<%=`, `<%==`, `<%@ include %>` (`[DIFF-001]`).
     - `/home/doug/threadEU/source/keylist.e` → confirmado que `try`/`catch`/`finally`/`throw` não são keywords (`[DIFF-002]`).
     - `/home/doug/eu-json/include/ext/json/json.e` → verificada API disponível do `eu-json` (`[INS-003]`).
     - `/home/doug/eu-ecosystem/INSIGHTS_SHARED.md` → importados cuidados cross-platform/WSL2 relevantes.
  4. Criado repositório GitHub público `https://github.com/xfox26/eumt-lsp` com remote `origin`.
  5. Criados `AGENTS.md` (+ symlinks `CLAUDE.md`, `GEMINI.md`), `.gitignore`, `README.md` e toda a estrutura `project_docs/`.
- **Pendências:** Respostas do usuário para as `open_questions` registradas em `project_docs/STATE.json`.

## 2027-01-01 — Fase 0 (cont.): Decisões confirmadas e Node.js LTS instalado
- **Ações realizadas:**
  1. Registradas decisões `[ADR-003]` (usar `ext/json` atrás de adaptador modular), `[ADR-005]` (tags `.eup` reais do `eu-web`; `<%--...%>` é `<%` com comentário Euphoria), `[ADR-006]` (alinhamento estrito a `threadEU/source/keylist.e`) e `[ADR-007]` (Node.js via `nvm`).
  2. Instalados `nvm v0.42.0`, Node.js LTS `v26.15.1` e `npm 11.21.3` em `~/.nvm` (default alias `lts/*`). `[RISK-001]` resolvido.
  3. Atualizados `CONTEXT.md`, `STATE.json`, `DECISIONS.md`, `BUGS.md` e `CHANGELOG.jsonl`.
- **Pendências:** Aguardar escolha do usuário sobre **layout do repositório/monorepo** e **licença**.

## 2027-01-01 — Fase 0 concluída: Layout Opção C, Licença MIT e keywords contextuais
- **Ações realizadas:**
  1. Confirmados Opção C (`[ADR-008]`) e Licença MIT (`[ADR-009]`); criado `/home/doug/eumt-lsp/LICENSE`.
  2. Verificado em `/home/doug/threadEU/source/scanner.e` (linhas 626, 2210, 2271) que `namespace` e `as` são keywords contextuais (`[INS-006]`).
  3. Atualizados `AGENTS.md`, `README.md`, `.gitignore` e todos os documentos de `project_docs/` (`CONTEXT.md`, `STATE.json`, `ROADMAP.md`, `DECISIONS.md`, `BUGS.md`, `INSIGHTS.md`, `CHANGELOG.jsonl`).
- **Pendências:** Nenhuma dúvida aberta. Próximo passo: Fase 1 (`editors/vscode/`).

## 2027-01-01 — Fase 1 concluída: Gramáticas TextMate + Extensão Base (`editors/vscode/`)
- **Arquivos criados em `editors/vscode/`:**
  - `package.json`, `tsconfig.json`, `language-configuration.json`, `language-configuration-eup.json`, `.vscodeignore`, `README.md`, `LICENSE`
  - `syntaxes/euphoriamt.tmLanguage.json` (`source.euphoriamt`)
  - `syntaxes/euphoriamt-eup.tmLanguage.json` (`text.html.eup`)
  - `syntaxes/euphoriamt-eup.injection.tmLanguage.json` (`text.html.eup.injection`)
  - `snippets/euphoriamt.code-snippets`
  - `scripts/validate-grammars.mjs` (validação via `vscode-textmate` + `vscode-oniguruma`)
- **Validação executada:** `npm run validate`
  - 8/8 arquivos JSON válidos.
  - Paridade `threadEU/source/keylist.e`: 44 keywords, 4 tipos, 95 built-ins (0 faltando, 0 proibidos).
  - Tokenização OK em casos de borda (`#`, `0x`, `0b`, `0t`, `0d`, `"""..."""`, `` `...` ``, `x"..."`, `b"..."`, `/* /* */ */`, `--**`, `namespace`/`as`, `ns:func()`, `<%--...%>`, `<%=`, `<%==`, `<%@ include`).
  - Arquivos reais OK: `/home/doug/threadEU/include/std/try.e` (124 linhas) e `/home/doug/eu-web/demo/ext/web/simple-server/pages/index.eup` (34 linhas).
  - Embedding em atributos HTML (`<a href="<%= url %>">`) OK via injection grammar (`[INS-008]`).
- **Pendências:** Fase 2 (`src/runner.ts`, `src/exerr.ts` e testes unitários).

## 2027-01-01 — Fase 2 concluída: Runner, parser de `ex.err` e `UPSTREAM_FEEDBACK.md`
- **Ações realizadas:**
  1. Criado `project_docs/UPSTREAM_FEEDBACK.md` e atualizados `AGENTS.md` e `project_docs/README.md` com a regra obrigatória de registrar bugs (`[UP-BUG-NNN]`) e melhorias (`[UP-IMP-NNN]`) para `threaded_euphoria` core e libs do bundle (registrados `[UP-IMP-001]`–`[UP-IMP-003]`).
  2. Verificado formato real de `ex.err` (runtime multi-arquivo e `type_check failure`), `eui -test` (`<0135>::` + caret) e `eui -batch` no Linux (`[INS-010]`).
  3. Implementados em `editors/vscode/`:
     - `src/exerr.ts` (parser puro sem dependência de `vscode`, suportando Windows `C:\`/`C:/`/UNC, Linux `/`, paths relativos, códigos `<NNNN>::`, warnings e call stack completo).
     - `src/runner.ts` (`runFile`, `runInTerminal`, `testFile`, `translateFile`, `openLastExErr`, `DiagnosticCollection("eumt-exerr")`, `relatedInformation` para call stack e abertura automática do arquivo do erro).
     - `src/extension.ts` (ativação e registro dos 5 comandos).
     - `test/exerr.test.ts` (7 casos cobrindo saídas reais e cross-platform).
- **Validação executada:**
  - `npm run compile` (`tsc -p ./`) → 0 erros (após adicionar `"types": ["node"]`, `[INS-009]`).
  - `npm test` (`node --test ./test/*.test.ts`) → **7/7 passing** (6.4 ms).
  - `npm run validate` → **OK** (8 JSONs, paridade `keylist.e`, tokenização real `.e`/`.eup` + injection).
- **Pendências:** Fase 3 (core `eumt-lsp` em Euphoria MT na raiz).

## 2027-01-01 — Fase 3 concluída: Core `eumt-lsp` em Euphoria MT
- **Arquivos criados na raiz (Opção C):**
  - `eu.cfg` (`-i src`)
  - `src/json_adapter.e` (Layer 2 typed do `eu-json`, zero `std/map.e`, `[ADR-003]`, `[INS-011]`)
  - `src/uri.e` (POSIX, Windows `C:\`/UNC, `%20`, `c%3A/`, `path_key`)
  - `src/rpc.e` (`Content-Length` em bytes, `\r\n\r\n`, `_setmode` no Windows, JSON-RPC 2.0, log apenas em `stderr`/`--log`)
  - `src/config.e` (`eu.cfg`, seções `[all]`/`[interpret]`/`[translate]`/`[windows]`/`[unix]`/`[linux]`, `EUINC`, `resolve_include`)
  - `src/eup_virtual.e` (`<%`, `<%=`, `<%==`, `<%@ include %>`, comprimento/linha/coluna 1:1)
  - `src/lexer.e` e `src/parser.e` (docblocks `--**`, comentários aninhados, todos os literais, params com default/namespace, variáveis locais, recuperação em código incompleto)
  - `src/builtins_db.e` (4 tipos + 95 built-ins = 99 entradas, paridade total com `keylist.e`)
  - `src/main.ex` (CLI `--stdio`/`--log`/`--cfg`/`--version` e loop LSP)
  - `tests/test_rpc.ex`, `tests/test_lexer_parser.ex`, `tests/test_eup_virtual.ex`
- **Correções durante validação:**
  - `src/uri.e`: removido subscript direto em retorno de função (`[INS-012]`).
  - `src/main.ex`: renomeada variável `entry` → `doc_entry` (keyword).
  - `src/parser.e`: substituído `or` em inicialização de `at_stmt_start` por `if/elsif` (short-circuit).
  - `tests/test_rpc.ex` / `test_lexer_parser.ex`: `test_assert` → `test_true`.
- **Validação executada:**
  - `eui -batch -test src/main.ex` → **syntax OK**.
  - `eutest -verbose tests/test_rpc.ex tests/test_lexer_parser.ex tests/test_eup_virtual.ex` → **3/3 files, 100% success**.
  - Checagem `keylist.e` parity → `kw=44 missKw=0 predef=100 missBi=0`.
  - Smoke test real `stdio` JSON-RPC (`initialize` → `initialized` → `didOpen` → `hover` → `shutdown` → `exit`) → **exit 0, stderr 0 bytes, PASSED**.
- **Feedback upstream adicionado:** `[UP-IMP-004]` (`std/io.e:set_binary_mode`).
- **Pendências:** Fase 4 (indexação multi-thread, provedores LSP e integração no VS Code).

## 2027-01-01 — Fase 4 concluída: Indexação multi-thread, provedores LSP e `vscode-languageclient`
- **Arquivos criados/alterados:**
  - `src/rpc.e`: adicionados `mutex`es `g_stdout_mtx` e `g_log_mtx` (`rpc:init_locks()`) para escrita thread-safe em `stdout` e logs.
  - `src/lexer.e`: exportada `all_keywords()`.
  - `src/workspace_index.e`: worker OS thread (`std/thread.e`) publicando snapshots em sequências puras via channel (`chan_send` / `chan_try_recv`).
  - `src/providers/common.e`: helpers compartilhados (`word_at`, `active_routine_at`, `resolve_imports` seguindo 1 nível de `public include`).
  - `src/providers/completion.e`, `signature.e`, `hover.e`, `navigation.e`, `diagnostics.e`.
  - `src/main.ex`: ciclo completo com todos os provedores, `--eui <path>`, `widx:poll_updates()`, `prov_diag:check_async()` e `thread_join_all()` no `shutdown`.
  - `tests/test_providers.ex`.
  - `editors/vscode/src/extension.ts` + dependência `vscode-languageclient`.
- **Correções durante validação:**
  - `completion.e` / `signature.e` / `test_providers.ex`: renomeado parâmetro `label` → `lbl`/`sig_lbl`/`target_lbl` (keyword).
  - `diagnostics.e`: hoisted `CHECKABLE_EXTS` para nível de módulo, trocado `system_exec` por `system` (redirecionamento shell), e isolado `eui -batch -test` em diretório temporário (`[UP-IMP-005]`).
  - `main.ex`: corrigido `end function` → `end procedure` em `remove_document` e adicionado `thread_join_all()` no `shutdown` (`[INS-013]`).
- **Validação executada:**
  - `eui -batch -test src/main.ex` → **syntax OK**.
  - `eutest -verbose tests/test_rpc.ex tests/test_lexer_parser.ex tests/test_eup_virtual.ex tests/test_providers.ex` → **4/4 files, 100% success**.
  - E2E real `stdio` JSON-RPC → **exit 0, stderr 0 bytes, 9 msgs, 2 `publishDiagnostics` assíncronos, 144 arquivos indexados em background**.
  - `editors/vscode`: `npm run compile` (0 erros), `npm test` (7/7), `npm run validate` (OK).
- **Pendências:** Fase 5 (build `euc` Linux/Windows, empacotamento `.vsix` e validação E2E com binário compilado).

## 2027-01-01 — Fase 5 concluída: Builds `euc` (Linux + Windows x64), `.vsix` e E2E completo
- **Arquivos criados/alterados:**
  - `src/providers/diagnostics.e`: resolve `<file_dir>/eu.cfg` em caminhos absolutos `-i <dir>` ao executar `eui -batch -test` em diretório temporário (`[UP-IMP-008]`).
  - `scripts/build-lsp.sh`: build `euc` para `linux-x64` e cross-compile `windows-x64` (`-cc-prefix x86_64-w64-mingw32-`, `USE_CCACHE=1`, `-j2`, cópia de `libeujson.so`/`eujson.dll` para `build/lib/` e `editors/vscode/lib/`, `[UP-IMP-006]`, `[UP-IMP-007]`).
  - `scripts/build-vsix.sh`: compile + test + validate + `vsce package` em `editors/vscode/` → `build/eumt-vscode.vsix`.
  - `scripts/e2e-test.mjs`: suíte E2E reutilizável cobrindo `eu.cfg`, `ns:`, locais, built-ins, `.eup` guard/código, nested `signatureHelp`, `hover`, `definition` (símbolo + `include`), `documentSymbol`, `publishDiagnostics` (clean=0, bad=`0135`), zero stderr e zero vazamento `ex.err`.
  - `.gitignore`: adicionado `editors/vscode/lib/`.
  - `editors/vscode/package.json` / `package-lock.json`: fixado `@types/vscode@1.85.0` para compatibilidade com `vsce`.
- **Validação executada:**
  - `./scripts/build-lsp.sh --platform linux-x64 --stage-vscode` → `build/linux-x64/eumt-lsp` (**864 KB**, 18 s).
  - `./scripts/build-lsp.sh --platform windows-x64` → `build/windows-x64/eumt-lsp.exe` (**1,5 MB**, 67 s).
  - `node scripts/e2e-test.mjs ./build/linux-x64/eumt-lsp` → **PASSED in 674 ms** (msgs=14, diags=3, stderr=0, no `ex.err` leak).
  - `node scripts/e2e-test.mjs ./editors/vscode/bin/eumt-lsp` → **PASSED in 698 ms**.
  - `node scripts/e2e-test.mjs` (`eui src/main.ex`) → **PASSED in 1655 ms**.
  - Windows x64 (`./build/windows-x64/eumt-lsp.exe`): `--version` → `eumt-lsp 0.1.0` (**exit 0**); handshake `stdio` JSON-RPC → **exit 0, stderr 0, `Content-Length` binário exato (`_setmode` OK)**.
  - `./scripts/build-vsix.sh` → `build/eumt-vscode.vsix` (**964 KB**, 250 arquivos).
- **Feedback upstream adicionado:** `[UP-IMP-006]` (`eu-json` `loader.e`), `[UP-IMP-007]` (`euc` flags duplicadas + `--help`), `[UP-IMP-008]` (`eui -c eu.cfg` `-i` relativo).
- **Pendências:** Rodada upstream (`UPSTREAM_FEEDBACK.md`) + limpeza dos workarounds quando as melhorias upstream entrarem + ajuste `eui_dir` via `--eui` (`[INS-014]`).

## 2027-01-01 — Adoção das 8 melhorias upstream (`[UP-IMP-001]`–`[UP-IMP-008]`)
- **Runtime local atualizado:** `Threaded Euphoria Interpreter v4.2.0-threaded.11 release` (`68e070e`, 2027-01-01), `eu-json v0.1.4`, `eu-web 429f162`.
- **Mudanças aplicadas:**
  - `src/rpc.e`: trocado `open_dll("msvcrt.dll")`/`_setmode` por `io:set_binary_mode(io:STDIN/STDOUT, 1)` (`[UP-IMP-004]`).
  - `src/eup_virtual.e`: reutiliza `ext/web/compiler.e:web_tokenize_eup()` (`[UP-IMP-003]`).
  - `src/providers/diagnostics.e`: removido temp dir isolado; usa `eui -batch -test -no-exerr -json -c <cfg>` + parse JSON Lines com fallback textual (`[UP-IMP-001]`, `[UP-IMP-005]`, `[UP-IMP-008]`).
  - `src/main.ex`: inferência automática de `eui_dir` via `--eui`/`PATH` (`[INS-014]`).
  - `scripts/build-lsp.sh`: `-con -arch X86_64` explícitos e `libeujson.so`/`eujson.dll` em `<exe_dir>/lib/` e `editors/vscode/bin/lib/` (`[UP-IMP-006]`, `[UP-IMP-007]`).
  - `editors/vscode/scripts/validate-grammars.mjs`: paridade direto de `eui --dump-builtins` (`[UP-IMP-002]`).
  - `editors/vscode/src/exerr.ts`, `runner.ts`, `test/exerr.test.ts`: `parseJsonDiagnostics()` + `-no-exerr -json` em `testFile()` (8/8 testes).
  - `tests/test_providers.ex`: adicionado teste de JSON Lines; `tests/test_eup_virtual.ex`: ajustado comentário para multilinhas e registrado **`[UP-BUG-001]`** em `UPSTREAM_FEEDBACK.md`.
- **Validação executada:**
  - `eui -batch -test -no-exerr src/main.ex` → **syntax OK**.
  - `eutest -verbose tests/test_*.ex` → **4/4 arquivos (100%)**.
  - `node scripts/e2e-test.mjs ./build/linux-x64/eumt-lsp` → **PASSED em 786 ms** (142 arquivos indexados, zero `ex.err`, `stderr=0`).
  - `node scripts/e2e-test.mjs ./editors/vscode/bin/eumt-lsp` → **PASSED em 802 ms**.
  - `node scripts/e2e-test.mjs` (`eui src/main.ex`) → **PASSED em 1.853 ms**.
  - Lazy-load `/tmp/eumt_noli_test --version` (sem `lib/`) → `eumt-lsp 0.1.0` (**exit 0**).
  - `./scripts/build-vsix.sh` → `build/eumt-vscode.vsix` (**990 KB**, 250 arquivos, `bin/eumt-lsp` + `bin/lib/libeujson.so`, `tsc` 0 erros, **8/8 testes**, `eui --dump-builtins` 44+2 keywords, 4 tipos, 95 built-ins OK).
  - Windows x64 (`./build/windows-x64/eumt-lsp.exe`, 1,5 MB, `eujson.dll` em `build/windows-x64/lib/`): `--version` OK, handshake `stdio` JSON-RPC OK (**exit 0, `stdout_bytes=499`, `stderr` agora entregue graças ao fix `be_w.c`, `eui_dir=C:/Euphoria/bin`, 270 arquivos indexados**).
- **Novo bug upstream registrado:** `[UP-BUG-001]` (`eu-web` `find_tag_end()` engole `%>` em `<%-- comment %>` de linha única e não aninha `/* /* */ */`).

## 2027-01-01 — Encerramento de `[UP-BUG-001]` (falso positivo)
- Confirmado em `/home/doug/eu-web/docs/ext/web/ARCHITECTURE.md` (§6.1–6.2, linha 162) que `--` ignorar `%>` na mesma linha é o contrato oficial do `eu-web` (usar `<%-- comment\n%>` ou `<% /* comment */ %>`).
- `[UP-BUG-001]` marcado como `descartado` em `UPSTREAM_FEEDBACK.md`; `ROADMAP.md`, `STATE.json`, `INSIGHTS.md` e comentário de `tests/test_eup_virtual.ex` atualizados. Zero pendências upstream abertas.

## 2027-01-01 — Preparação para VS Code Marketplace / Open VSX + CI/CD
- **Mudanças aplicadas:**
  - Copiado ícone `/home/doug/EuArchive/public/logo-128.png` → `editors/vscode/images/icon.png` e referenciado em `package.json` (`icon`, `homepage`, `bugs`).
  - Adicionado `esbuild` em `editors/vscode/` (`npm run bundle`, `vscode:prepublish`) e `node_modules/**` em `.vscodeignore` (`--no-dependencies`).
  - Criado `editors/vscode/CHANGELOG.md` e enriquecido `editors/vscode/README.md`.
  - Atualizado `scripts/build-vsix.sh` com suporte a `--target linux-x64|win32-x64` (empacotando binário + `lib/` específico da plataforma).
  - Criados `.github/workflows/ci.yml` (push/PR em `master`) e `.github/workflows/release.yml` (tags `v*`: builds Linux/Windows, GitHub Release automático e publish condicional para Marketplace via `VSCE_PAT` e Open VSX via `OVSX_TOKEN`).
- **Validação:**
  - `./scripts/build-vsix.sh --target linux-x64` → `build/eumt-vscode-linux-x64.vsix` (**18 files, 637 KB, 0 warnings**).
  - `./scripts/build-vsix.sh --target win32-x64` → `build/eumt-vscode-win32-x64.vsix` (**18 files, 820 KB, 0 warnings**).

## 2027-01-01 — Release oficial `v0.1.0` verde sobre `EuphoriaMT v1.0.0`
- Migrados `.github/workflows/ci.yml` e `release.yml` para `xfox26/EuphoriaMT` (`v1.0.0`) e cross-compile `win32-x64` via MinGW MSVCRT no `ubuntu-latest` (`[UP-BUG-002]` registrado).
- Run `53223137875` **100% verde**: `eumt-vscode-linux-x64.vsix` (638 KB) e `eumt-vscode-win32-x64.vsix` (840 KB) publicados no Release `v0.1.0`.
- Atualizados `README.md` completo, metadados do repositório GitHub (`description`, `homepage`, `topics`) e notas do Release `v0.1.0`.

## 2027-01-01 — Mudança para `.vsix` único universal (Linux + Windows)
- `editors/vscode/src/extension.ts` resolve automaticamente `bin/${process.platform}-${process.arch}/eumt-lsp[.exe]` (mantendo fallback `bin/` e `eui src/main.ex`).
- `scripts/build-vsix.sh` e `.github/workflows/release.yml` agora geram um único `build/eumt-vscode.vsix` universal (**20 arquivos, 1,29 MB, 0 warnings**).

## 2027-01-02 — Implementação completa de `EUMT_LSP_DOCS_HANDOFF.md`
- **`[P0]` `src/parser.e` (`collect_docblock()`):** limite rígido em `--****` (não vaza cabeçalhos de seção), permite até 1 linha em branco após bloco `--**` (nunca para comentários `--` comuns) e preserva indentação extra em blocos `` ```euphoria ``.
- **`[P1]` `src/providers/common.e`, `hover.e`, `completion.e`:** adicionado `format_doc_markdown()` (normalização de GitHub Alerts `> [!WARNING]`/`CAUTION`/`IMPORTANT`/`TIP`/`NOTE`), `docs_anchor()`, `docs_url_for_builtin()` e `docs_url_for_path()` com links clicáveis `[Docs ↗](https://docs.euphoriamt.org/...)` no Hover.
- **`[P1]` `scripts/sync-builtins-from-docs.py`:** sincronizado `src/builtins_db.e` (99 entradas) direto de `docs/docs-index.json` + `eui --dump-builtins`.
- **`[P2]` `src/providers/signature.e`:** adicionado `trim_for_signature()` removendo `**Example`, `**See Also` e code fences de `signatureHelp`.
- **`[P2]` Testes:** `tests/test_lexer_parser.ex` e `tests/test_providers.ex` expandidos (incluindo checagem real em `std/thread.e` e `std/sequence.e`: 100% rotinas públicas com `SYM_DOC`, zero marcadores Creole).
- **Validação:** `eui -batch -test -no-exerr src/main.ex` OK, `eutest` **4/4 (100%)**, `build/linux-x64/eumt-lsp` (954 KB) + E2E OK.

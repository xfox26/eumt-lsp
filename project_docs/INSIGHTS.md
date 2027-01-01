# INSIGHTS — Descobertas Técnicas Verificadas

Formato: `[INS-NNN] Título` — Data, Evidência (caminho/comando), Descoberta.

---

### `[INS-001]` `threadEU/source/keylist.e` é a fonte autoritativa de keywords e built-ins
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/threadEU/source/keylist.e` (242 linhas)
- **Descoberta:** Contém todas as `SC_KEYWORD` e `SC_PREDEF` (incluindo `K_NUM_ARGS`, `K_CODE`, `K_DEF_ARGS` para argumentos padrão como `printf`, `find`, `match`, `open`, `system`, `head`, `tail`, `remove`, `replace`, `c_func`, `c_proc`, etc.). Ideal para gerar/conferir `eumt-lsp/src/builtins_db.e` e a gramática TextMate sem erros ou alucinações.

### `[INS-002]` `eu-web` faz hoist de `include` dentro de `<% ... %>`
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/eu-web/include/ext/web/compiler.e` (linha 510)
- **Descoberta:** Templates `.eup` podem conter declarações `include ...` dentro de blocos `<% ... %>`; o `eup_virtual.e` e o `parser.e` devem extrair esses `include`s normalmente ao mascarar o HTML externo.

### `[INS-003]` `ext/json` (`eu-json`) oferece 3 camadas em `include ext/json/json.e`
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/eu-json/include/ext/json/json.e`
- **Descoberta:** `namespace json` já está instalado em `/home/doug/.local/opt/threaded-euphoria-4.2.0-linux-x64/include/ext/json/`. Expõe API simples (`json_decode`, `json_get`, `json_encode`, `json_encode_map`), API completa com handles/RFC 6901/JSON5 (`doc.e`) e helpers threaded (`json_load_frozen` via `shared_freeze()`).

### `[INS-004]` Repositório legado `xfox26/language-Euphoria` no GitHub
- **Data:** 2027-01-01
- **Evidência:** `gh repo list xfox26 --limit 15`
- **Descoberta:** Existe um repositório antigo do próprio usuário (`xfox26/language-Euphoria`, atualizado há ~10 anos). Pode servir como referência histórica opcional para a gramática TextMate, se relevante.

### `[INS-005]` Ambiente Euphoria MT local é zero-config
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/.local/opt/threaded-euphoria-4.2.0-linux-x64/bin/eu.cfg`
- **Descoberta:** `bin/eu.cfg` contém apenas `[translate] -arch X86_64 -gcc -con`. Os caminhos de `include`, `eudir` e `lib` são auto-resolvidos pelo binário (`[EINS-016]`). Em `eumt-lsp/src/config.e`, é importante inferir o `include/` relativo ao diretório pai do binário `eui` quando `eu.cfg` não listar `-i`.

### `[INS-006]` `namespace` e `as` são keywords contextuais em `threadEU/source/scanner.e`
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/threadEU/source/scanner.e` (linhas 626, 2210, 2271)
- **Descoberta:** Embora não estejam em `keylist.e`, `namespace` (declaração de módulo) e `as` (cláusula de `include foo.e as ns`) são reconhecidas contextualmente pelo scanner/parser. Incluir ambas na gramática TextMate (com escopo contextual quando apropriado) e no `lexer.e`/`parser.e`.

### `[INS-007]` Literais string/numéricos reais em `threadEU/source/scanner.e`
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/threadEU/source/scanner.e` (linhas 147, 1000–1015, 1159–1188, 1566–1575, 2104)
- **Descoberta:** Além de `#`/`0x`/`0b`/`0t`, o scanner suporta `0d` decimal explícito, separador `_`, strings raw `"""..."""` e `` `...` ``, e strings de bytes `x"..."` e `b"..."`. Já coberto em `euphoriamt.tmLanguage.json` e deve ser suportado também em `src/lexer.e` na Fase 3.

### `[INS-008]` Injection grammar necessária para `<%= ... %>` dentro de atributos HTML em `.eup`
- **Data:** 2027-01-01
- **Evidência:** `editors/vscode/scripts/validate-grammars.mjs` (teste em `<a href="<%= url %>">`)
- **Descoberta:** Sem uma injection grammar (`injectTo: ["text.html.eup"]`), o escopo de string `"..."` de `text.html.basic` captura `<%= url %>` antes das regras principais de `text.html.eup`. Resolvido com `syntaxes/euphoriamt-eup.injection.tmLanguage.json` e verificado via `vscode-textmate` + `vscode-oniguruma`.

### `[INS-009]` TypeScript 6 exige `"types": ["node"]` explícito em `tsconfig.json`
- **Data:** 2027-01-01
- **Evidência:** `tsc -p ./` em `editors/vscode/` (erro `TS2591: Cannot find name 'node:path'`)
- **Descoberta:** A versão mais recente do TypeScript instalada via npm não inclui `@types/node` automaticamente sem `"types": ["node"]` em `compilerOptions`. Adicionado em `editors/vscode/tsconfig.json`.

### `[INS-010]` Formato real de erro do `eui -batch` / `eui -test` / `ex.err`
- **Data:** 2027-01-01
- **Evidência:** Capturas reais de `eui` `v4.2.0-threaded.11` (`7c2fce3`) em `editors/vscode/test/exerr.test.ts`
- **Descoberta:**
  - Erros de parse (`eui -test`): `<file>:<line>\n<NNNN>:: <msg>\n<source_line>\n   ^` (caret indica coluna 1-based).
  - Erros de runtime (`ex.err` / stderr): `<file>:<line> [in (function|procedure|type) <routine>()]\n<msg>\n[    arg = val]\n\n... called from <file>:<line> ...`.
  - `eui -batch` funciona nativamente no Linux e no Windows (evita trava `"Press Enter"` no Windows em caso de erro).

### `[INS-011]` `eu-json` Layer 2 (`json_decode_typed` / `json_encode_typed`) ideal para LSP MT
- **Data:** 2027-01-01
- **Evidência:** `/home/doug/eu-json/include/ext/json/codec.e` e `src/json_adapter.e`
- **Descoberta:** Layer 2 usa apenas sequências puras do Euphoria (zero handles `std/map.e`), sendo 100% segura para cruzar `thread_create()` / `chan_send()` / `shared_freeze()`. `ja:parse()` usa `json_parse` + `json_decode_val_typed` + `json_free` para distinguir `null` válido de erro de parse.

### `[INS-012]` Pegadinhas Euphoria confirmadas na Fase 3 (`entry`, subscript em retorno, short-circuit)
- **Data:** 2027-01-01
- **Evidência:** `src/uri.e`, `src/main.ex`, `src/parser.e`
- **Descoberta:**
  1. `entry` é keyword (`keylist.e`), não pode ser nome de variável.
  2. Euphoria não permite subscript direto no retorno de chamada (`fn()[1]`).
  3. Expressões `and`/`or` em inicialização de variáveis **não** fazem short-circuit (apenas em `if`/`elsif`/`while`).

### `[INS-013]` `eui -batch -test` cria `ex.err` no `cwd`; `shutdown` deve chamar `thread_join_all()`
- **Data:** 2027-01-01
- **Evidência:** E2E Fase 4 (`src/providers/diagnostics.e` e `src/main.ex`)
- **Descoberta:**
  1. Mesmo com `-test`, `eui` grava `ex.err` no diretório de trabalho atual quando há erro de sintaxe. Para não poluir o workspace do usuário, `diagnostics.e` executa `eui -batch -test` dentro de um diretório temporário isolado e remove `ex.err`/`out.txt` ao terminar.
  2. Chamar `thread_join_all()` no handler de `shutdown` evita o aviso `[threaded_euphoria WARNING] Main thread exited while N worker thread(s) were still RUNNING!` e garante que diagnósticos/snapshots em voo concluam com `exit 0`.
  3. `label` é palavra reservada (`keylist.e`) e `constant` não é permitido dentro de funções.

### `[INS-014]` Diferenças práticas entre `eui` e `euc` no `eumt-lsp`
- **Data:** 2027-01-01
- **Evidência:** `scripts/e2e-test.mjs` (binário `build/linux-x64/eumt-lsp` vs `eui src/main.ex`)
- **Descoberta:**
  1. Performance E2E: `eumt-lsp` compilado via `euc` concluiu a suíte em **674 ms** (vs **1.655 ms** no `eui`, ~2,4× mais rápido).
  2. O binário `euc` indexou `126` arquivos vs `146` no `eui` (porque `euc` não carrega `include/` do `eui` via `include_paths(0)` quando invocado fora do `eui`; futuro ajuste: inferir `eui_dir` a partir de `--eui`).
  3. `@types/vscode` precisa ser fixado em `1.85.0` para casar com `engines.vscode: ^1.85.0` no `vsce package`.

### `[INS-015]` Migração para APIs upstream (`68e070e`, `eu-json v0.1.4`, `eu-web 429f162`)
- **Data:** 2027-01-01
- **Evidência:** `src/rpc.e`, `src/eup_virtual.e`, `src/providers/diagnostics.e`, `src/main.ex`, `scripts/build-lsp.sh`, `editors/vscode/src/{exerr,runner}.ts`
- **Descoberta:**
  1. `eui -batch -test -no-exerr -json` emite JSON Lines em `stderr` com `{severity, kind, code, file, line, column, message, source_line, stack}`, zero `ex.err`, e resolve `-i` relativo contra o diretório do `-c eu.cfg`.
  2. `eu-json` `v0.1.4` faz lazy-load (`eumt-lsp --version` funciona sem `libeujson.so`) e busca `<exe_dir>/lib/` diretamente.
  3. `eu-web` `web_tokenize_eup()` funciona bem para tags reais; o comportamento de `--` engolir `%>` na mesma linha é intencional e documentado em `/home/doug/eu-web/docs/ext/web/ARCHITECTURE.md` §6.1–6.2 (usar `<%-- comment\n%>` ou `<% /* comment */ %>`). `[UP-BUG-001]` descartado como falso positivo.

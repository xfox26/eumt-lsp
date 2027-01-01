# UPSTREAM_FEEDBACK — Bugs e Melhorias para Repos Upstream

> Registro dedicado de bugs e oportunidades de melhoria encontrados durante o desenvolvimento do **`eumt-lsp`** que pertencem ao **`threaded_euphoria` (core)** ou às **libs do bundle (`eu-json`, `eu-web`, `eu-sqlite`, etc.)**, prontos para envio aos respectivos agentes/repositórios.

## Convenções

- `[UP-BUG-NNN]` — Bug upstream (comportamento incorreto, crash, divergência de contrato, vazamento, etc.).
- `[UP-IMP-NNN]` — Melhoria upstream (nova flag/API, otimização de performance, ergonomia para LSP/IDE, documentação).
- **Status:** `aberto` | `enviado` | `corrigido` | `descartado`.
- Sempre incluir: **Alvo** (repo/lib), **Versão verificada**, **Evidência** (comando/arquivo/linha), **Impacto no `eumt-lsp`** e **Sugestão**.

---

## Bugs Upstream

*(Nenhum bug upstream confirmado até o momento.)*

---

## Melhorias Upstream

### `[UP-IMP-001]` Flag opcional de saída estruturada (JSON) em `eui -test` e dump de erro
- **Status:** aberto
- **Alvo:** `threaded_euphoria` (core)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:** Saída atual de `eui -test` e `ex.err` (verificada na Fase 2 em `editors/vscode/src/exerr.ts`).
- **Impacto no `eumt-lsp`:** Hoje `exerr.ts` e `diagnostics.e` dependem de parsing regex sobre texto humano (`<file>:<line>`, `<NNNN>::`, caret `^`, `... called from ...`). Uma saída JSON estruturada opcional (ex.: `eui -test --json` ou `EX_ERR_JSON=1`) eliminaria ambiguidades com caminhos contendo `:`, mensagens multilinha e colunas exatas.
- **Sugestão:** Emitir `{severity, code, file, line, column, message, stack:[...]}` em JSON Lines quando habilitado.

### `[UP-IMP-002]` Manifesto/comando para exportar keywords e built-ins do runtime (`eui --dump-builtins`)
- **Status:** aberto
- **Alvo:** `threaded_euphoria` (core)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:** `/home/doug/threadEU/source/keylist.e` (44 keywords, 4 tipos, 95 built-ins; `namespace` e `as` contextuais em `scanner.e`).
- **Impacto no `eumt-lsp`:** Permite sincronizar automaticamente `syntaxes/euphoriamt.tmLanguage.json` e `src/builtins_db.e` com novas versões do `threaded_euphoria` sem scripts acoplados ao layout interno de `source/keylist.e`.
- **Sugestão:** Script de release ou flag em `eui` que exporta JSON com `{keywords, contextual_keywords, types, builtins}` incluindo aridade e argumentos padrão (`K_DEF_ARGS`).

### `[UP-IMP-003]` Expor/documentar contrato oficial das tags `.eup` (e helper de AST/mapa de spans)
- **Status:** aberto
- **Alvo:** `eu-web`
- **Versão verificada:** `/home/doug/eu-web/include/ext/web/compiler.e` (2027-01-01)
- **Evidência:** Tags reais (`<%`, `<%=`, `<%==`, `<%@ include %>`) divergiram da spec inicial do `eumt-lsp` (`[DIFF-001]`).
- **Impacto no `eumt-lsp`:** Um helper reutilizável em `eu-web` (ou spec curta em `docs/`) para tokenizar/listar spans de tags `.eup` com `(start_offset, end_offset, kind, line, col)` evitaria duplicar a lógica de parsing entre `eu-web` e `eumt-lsp/src/eup_virtual.e` e garantiria paridade em evoluções futuras.

### `[UP-IMP-004]` Helper portável de modo binário para `stdin`/`stdout` em `std/io.e`
- **Status:** aberto
- **Alvo:** `threaded_euphoria` (core / `std/io.e`)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:** `src/rpc.e` (`init_stdio_binary()` precisa chamar `open_dll("msvcrt.dll")` + `_setmode(fd, #8000)` no Windows).
- **Impacto no `eumt-lsp`:** Todo protocolo binário sobre `stdio` (LSP, DAP, MCP, CLI pipes) no Windows depende de `_setmode` manual.
- **Sugestão:** Adicionar `std/io.e:set_binary_mode(integer fn)` (no-op em POSIX, `_setmode(_fileno, _O_BINARY)` em Windows).

### `[UP-IMP-005]` `eui -test` gera `ex.err` no `cwd` (adicionar flag `--no-exerr` / suprimir em `-test`)
- **Status:** aberto
- **Alvo:** `threaded_euphoria` (core)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:** `cd /tmp/eumt_dtest && eui -batch -test bad.ex > out.txt 2>&1` gravou `/tmp/eumt_dtest/ex.err` (215 bytes).
- **Impacto no `eumt-lsp`:** Exige workaround em `src/providers/diagnostics.e` rodando `eui -batch -test` dentro de um diretório temporário isolado para evitar poluir o repositório do usuário com `ex.err` a cada salvamento/abertura.
- **Sugestão:** Suprimir criação de `ex.err` quando `-test` for passado (ou adicionar flag `-no-exerr` / `-batch-quiet`).

### `[UP-IMP-006]` `eu-json` `loader.e` (e `LOADER_TEMPLATE.e`) não busca `<exe_dir>/lib/` nem `<exe_dir>/`
- **Status:** aberto
- **Alvo:** `eu-json` (e `eu-ecosystem/LOADER_TEMPLATE.e`)
- **Versão verificada:** `/home/doug/eu-json/include/ext/json/loader.e` (linhas 102–145)
- **Evidência:** `./build/linux-x64/eumt-lsp --version` falhou com `ERROR [eu-json]: could not load shared library (expected lib/libeujson.so or lib/eujson.dll).` mesmo antes de executar `main()`.
- **Impacto no `eumt-lsp`:** Apps compilados via `euc` (como `editors/vscode/bin/eumt-lsp`) precisam colocar `libeujson.so`/`eujson.dll` em `<exe_dir>/../lib/` (`editors/vscode/lib/`).
- **Sugestão:** Adicionar `<exe_dir>/lib/` e `<exe_dir>/` na lista de busca de `load_ext_library()` (e considerar lazy-load para que `--version`/`--help` funcionem mesmo sem a DLL).

### `[UP-IMP-007]` `euc` rejeita `-con`/`-arch` duplicados e `euc --help` exibe códigos `<0356>::`/`<0600>::`
- **Status:** aberto
- **Alvo:** `threaded_euphoria` (core / `euc`)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:**
  - `euc -con ...` → `option 'con' must not occur more than once in the command line.` (já está em `bin/eu.cfg`).
  - `euc -arch X86_64 ...` → `option 'arch' must not occur more than once in the command line.`
  - `euc --help` imprime `<0356>::`, `<0600>::` e `Command line argument [1] requires a parameter` na descrição de `-lib-pic`.
- **Sugestão:** Tornar flags idempotentes (`-con`, `-arch`, `-gcc`) substituíveis na CLI sobre `eu.cfg` e limpar as strings de `euc --help`.

### `[UP-IMP-008]` `eui -c <cfg>` resolve `-i` relativo contra `cwd`, não contra o diretório do `eu.cfg`
- **Status:** aberto
- **Alvo:** `threaded_euphoria` (core)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:** Em `scripts/e2e-test.mjs`, rodar `eui -batch -test -c /tmp/eumt_p5_e2e/eu.cfg clean.ex` com `cwd=/tmp/eumt_diag_...` (onde `eu.cfg` contém `-i lib`) falhou com `<0052>:: can't find 'mathx.e'`.
- **Impacto no `eumt-lsp`:** Contornado em `src/providers/diagnostics.e` parseando `eu.cfg` e passando `-i <abs_dir>` diretamente.
- **Sugestão:** Resolver caminhos relativos `-i` dentro de um `eu.cfg` em relação à pasta do próprio `eu.cfg` (ou adicionar flag explícita para isso).

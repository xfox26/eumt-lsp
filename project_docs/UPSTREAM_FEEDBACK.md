# UPSTREAM_FEEDBACK — Bugs e Melhorias para Repos Upstream

> Registro dedicado de bugs e oportunidades de melhoria encontrados durante o desenvolvimento do **`eumt-lsp`** que pertencem ao **`threaded_euphoria` (core)** ou às **libs do bundle (`eu-json`, `eu-web`, `eu-sqlite`, etc.)**, prontos para envio aos respectivos agentes/repositórios.

## Convenções

- `[UP-BUG-NNN]` — Bug upstream (comportamento incorreto, crash, divergência de contrato, vazamento, etc.).
- `[UP-IMP-NNN]` — Melhoria upstream (nova flag/API, otimização de performance, ergonomia para LSP/IDE, documentação).
- **Status:** `aberto` | `enviado` | `corrigido` | `descartado`.
- Sempre incluir: **Alvo** (repo/lib), **Versão verificada**, **Evidência** (comando/arquivo/linha), **Impacto no `eumt-lsp`** e **Sugestão**.

---

## Bugs Upstream

### `[UP-BUG-002]` `EuphoriaMT` `v1.0.0` `windows-x64` `bin/eu.a` (MSVCRT) não linka no `windows-latest` (GCC 15.2 UCRT)
- **Status:** documentado *(decisão curto prazo: opção 3; avaliação `UCRT` registrada no roadmap `WIN-UCRT-1` / `INS-075`)*
- **Alvo:** `EuphoriaMT` (release `windows-x64` / `bin/eu.a`)
- **Versão verificada:** `EuphoriaMT v1.0.0` (`322923e`)
- **Evidência:** GitHub Actions `windows-latest` run `53222735217`:
  ```text
  C:/mingw64/bin/.../x86_64-w64-mingw32/bin/ld.exe:
    D:/a/_temp/eu/bin/eu.a(be_runtime.o): undefined reference to `_setjmp'
    D:/a/_temp/eu/bin/eu.a(be_runtime.o): undefined reference to `__imp___argc'
    D:/a/_temp/eu/bin/eu.a(be_thread.o): undefined reference to `_setjmp'
  ```
- **Causa:** `eu.a` do bundle foi cross-compilado contra `MSVCRT` (Debian MinGW), enquanto o `C:/mingw64` (GCC 15.2.0) pré-instalado no `windows-latest` usa `UCRT`.
- **Impacto no `eumt-lsp`:** Contornado em `.github/workflows/release.yml` fazendo cross-compile de `win32-x64` no `ubuntu-latest` com `gcc-mingw-w64-x86-64` (MSVCRT).
- **Sugestão:** Gerar/empacotar `eu.a` `windows-x64` com `UCRT` (ex.: direto no `windows-latest`) ou documentar o CRT exigido (`MSVCRT`) no guia de instalação Windows.
- **Resolução:** Requisito `MSVCRT` (incluindo incompatibilidade com `ucrt64` / `windows-latest` GCC 15.2 e erro exato `_setjmp`/`__imp___argc`) documentado em `docs/installing.txt` e `docs/e2c.txt`; avaliação futura de migração ou pacote `eu-ucrt.a` registrada como `WIN-UCRT-1` em `project_docs/ai/ROADMAP.json` e `[INS-075]` em `project_docs/ai/INSIGHTS.md`.

### `[UP-BUG-001]` `eu-web` `find_tag_end()` permite que comentário `--` engula `%>` na mesma linha (`<%-- comment %>`)
- **Status:** descartado *(falso positivo — comportamento intencional e documentado em `eu-web/docs/ext/web/ARCHITECTURE.md` §6.1–6.2)*
- **Alvo:** `eu-web` (`include/ext/web/compiler.e`, função `find_tag_end()`, linhas 129–174)
- **Versão verificada:** `eu-web` pós-`429f162` (2027-01-01)
- **Evidência:** Em `/home/doug/eu-web/docs/ext/web/ARCHITECTURE.md` (linha 162): *"Because closing-delimiter scanning honors Euphoria line comments, `%>` on the same line after `--` does not close the tag; put `%>` on the following line (`<%-- comment\n%>`) or use a Euphoria block comment (`<% /* comment */ %>`) for single-line comments."*
- **Conclusão:** `eumt-lsp/src/eup_virtual.e` (que reutiliza `web_tokenize_eup()`) e `tests/test_eup_virtual.ex` estão 100% conformes com o contrato oficial do `eu-web`.

---

## Melhorias Upstream

### `[UP-IMP-001]` Flag opcional de saída estruturada (JSON) em `eui -test` e dump de erro
- **Status:** corrigido (`threaded_euphoria` commits `03c8bfd1`, `68e070e3`)
- **Alvo:** `threaded_euphoria` (core)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:** Saída atual de `eui -test` e `ex.err` (verificada na Fase 2 em `editors/vscode/src/exerr.ts`).
- **Impacto no `eumt-lsp`:** Hoje `exerr.ts` e `diagnostics.e` dependem de parsing regex sobre texto humano (`<file>:<line>`, `<NNNN>::`, caret `^`, `... called from ...`). Uma saída JSON estruturada opcional (ex.: `eui -test --json` ou `EX_ERR_JSON=1`) eliminaria ambiguidades com caminhos contendo `:`, mensagens multilinha e colunas exatas.
- **Sugestão:** Emitir `{severity, code, file, line, column, message, stack:[...]}` em JSON Lines quando habilitado.
- **Resolução:** Implementadas as flags `-json`/`--json` e env `EX_ERR_JSON=1` emitindo JSON Lines UTF-8 em `stderr` (`{severity, kind, code, file, line, column, message, source_line?, routine?, thread_id?, stack:[...]}`) para erros de compilação, arquivo ausente (`source/main.e`), warnings (`source/error.e`), erros de runtime interpretados com pilha não-destrutiva + `thread_id` (`source/be_rterror.c`) e executáveis traduzidos `euc` (`source/be_runtime.c`), preservando `ex.err` humano quando não suprimido. Também corrigido bug legado no Windows (`source/be_w.c`) em que `stderr` redirecionado para pipe era engolido sem `EUCONS`. Validado em `linux-x64` e `windows-x64` (`tests/t_cli_tooling.e`, `docs/using_euphoria.txt`).

### `[UP-IMP-002]` Manifesto/comando para exportar keywords e built-ins do runtime (`eui --dump-builtins`)
- **Status:** corrigido (`threaded_euphoria` commits `03c8bfd1`, `68e070e3`)
- **Alvo:** `threaded_euphoria` (core)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:** `/home/doug/threadEU/source/keylist.e` (44 keywords, 4 tipos, 95 built-ins; `namespace` e `as` contextuais em `scanner.e`).
- **Impacto no `eumt-lsp`:** Permite sincronizar automaticamente `syntaxes/euphoriamt.tmLanguage.json` e `src/builtins_db.e` com novas versões do `threaded_euphoria` sem scripts acoplados ao layout interno de `source/keylist.e`.
- **Sugestão:** Script de release ou flag em `eui` que exporta JSON com `{keywords, contextual_keywords, types, builtins}` incluindo aridade e argumentos padrão (`K_DEF_ARGS`).
- **Resolução:** Adicionada flag `-dump-builtins`/`--dump-builtins` (disponível em `eui` e `euc`) em `source/dump_builtins.e` + `source/cominit.e`, emitindo JSON determinístico em `stdout` (`schema_version`, `version`, `tag`, `keywords`, `contextual_keywords` = `["as","namespace"]`, `types`, `builtins` com `kind`/`arity`/`min_args`/`max_args`/`default_arg_indices` direto de `source/keylist.e`, e `stdlib_concurrency` de `include/euphoria/keywords.e`). Validado em `linux-x64` e `windows-x64` (`tests/t_cli_tooling.e`, `docs/using_euphoria.txt`).

### `[UP-IMP-003]` Expor/documentar contrato oficial das tags `.eup` (e helper de AST/mapa de spans)
- **Status:** corrigido (`eu-web` commit `429f162`)
- **Alvo:** `eu-web`
- **Versão verificada:** `/home/doug/eu-web/include/ext/web/compiler.e` (2027-01-01)
- **Evidência:** Tags reais (`<%`, `<%=`, `<%==`, `<%@ include %>`) divergiram da spec inicial do `eumt-lsp` (`[DIFF-001]`).
- **Impacto no `eumt-lsp`:** Um helper reutilizável em `eu-web` (ou spec curta em `docs/`) para tokenizar/listar spans de tags `.eup` com `(start_offset, end_offset, kind, line, col)` evitaria duplicar a lógica de parsing entre `eu-web` e `eumt-lsp/src/eup_virtual.e` e garantiria paridade em evoluções futuras.
- **Resolução:** Implementado `web_tokenize_eup()` + constantes `EUP_TAG_*`/`EUP_TOK_*` em `include/ext/web/compiler.e` (reutilizando `find_tag_end()` e spans `path_start`/`path_end` para diretivas `"..."`/`'...'`) e contrato formal na Seção 6 de `docs/ext/web/ARCHITECTURE.md`.

### `[UP-IMP-004]` Helper portável de modo binário para `stdin`/`stdout` em `std/io.e`
- **Status:** corrigido (`threaded_euphoria` commits `03c8bfd1`, `68e070e3`)
- **Alvo:** `threaded_euphoria` (core / `std/io.e`)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:** `src/rpc.e` (`init_stdio_binary()` precisa chamar `open_dll("msvcrt.dll")` + `_setmode(fd, #8000)` no Windows).
- **Impacto no `eumt-lsp`:** Todo protocolo binário sobre `stdio` (LSP, DAP, MCP, CLI pipes) no Windows depende de `_setmode` manual.
- **Sugestão:** Adicionar `std/io.e:set_binary_mode(integer fn)` (no-op em POSIX, `_setmode(_fileno, _O_BINARY)` em Windows).
- **Resolução:** Implementada `std/io.e:set_binary_mode(integer fn, integer binary = 1)` via opcode `M_SET_BINARY_MODE` (`359`, `source/execute.h` + `source/be_machine.c`): aplica flush + `_setmode(_fileno(f), _O_BINARY/_O_TEXT)` no Windows (sem `open_dll("msvcrt.dll")`) e flush/no-op retornando `1` em POSIX. Validado em `linux-x64` e `windows-x64` (emitindo exatamente `b'X\nY'` sem `\r\n` no `STDOUT` do Windows; `tests/t_io_binary_mode.e`).

### `[UP-IMP-005]` `eui -test` gera `ex.err` no `cwd` (adicionar flag `--no-exerr` / suprimir em `-test`)
- **Status:** corrigido (`threaded_euphoria` commits `03c8bfd1`, `68e070e3`)
- **Alvo:** `threaded_euphoria` (core)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:** `cd /tmp/eumt_dtest && eui -batch -test bad.ex > out.txt 2>&1` gravou `/tmp/eumt_dtest/ex.err` (215 bytes).
- **Impacto no `eumt-lsp`:** Exige workaround em `src/providers/diagnostics.e` rodando `eui -batch -test` dentro de um diretório temporário isolado para evitar poluir o repositório do usuário com `ex.err` a cada salvamento/abertura.
- **Sugestão:** Suprimir criação de `ex.err` quando `-test` for passado (ou adicionar flag `-no-exerr` / `-batch-quiet`).
- **Resolução:** `eui -test` agora suprime automaticamente a criação de `ex.err` em `source/error.e`; adicionadas também a flag `-no-exerr`/`--no-exerr` e env `EX_NO_EXERR=1` propagadas ao runtime C via `M_ERR_OPTIONS` (`360`, `source/backend.e`, `source/be_rterror.c`, `source/be_runtime.c`), cobrindo erros de compilação e runtime em `eui` e `euc`. Validado em `linux-x64` e `windows-x64` (`tests/t_cli_tooling.e`, `docs/using_euphoria.txt`).

### `[UP-IMP-006]` `eu-json` `loader.e` (e `LOADER_TEMPLATE.e`) não busca `<exe_dir>/lib/` nem `<exe_dir>/`
- **Status:** corrigido (`eu-json` `v0.1.4` commits `589e566`/`5b03699` + `eu-ecosystem/LOADER_TEMPLATE.e` commit `e4da19e`)
- **Alvo:** `eu-json` (e `eu-ecosystem/LOADER_TEMPLATE.e`)
- **Versão verificada:** `/home/doug/eu-json/include/ext/json/loader.e` (linhas 102–145)
- **Evidência:** `./build/linux-x64/eumt-lsp --version` falhou com `ERROR [eu-json]: could not load shared library (expected lib/libeujson.so or lib/eujson.dll).` mesmo antes de executar `main()`.
- **Impacto no `eumt-lsp`:** Apps compilados via `euc` (como `editors/vscode/bin/eumt-lsp`) precisam colocar `libeujson.so`/`eujson.dll` em `<exe_dir>/../lib/` (`editors/vscode/lib/`).
- **Sugestão:** Adicionar `<exe_dir>/lib/` e `<exe_dir>/` na lista de busca de `load_ext_library()` (e considerar lazy-load para que `--version`/`--help` funcionem mesmo sem a DLL).
- **Resolução:** Atualizados `eu-json` (`v0.1.4`, `latest`) e `eu-ecosystem/LOADER_TEMPLATE.e`: ordem de busca estendida para `$EUJSON_LIB` (em `eu-json`), `<exe_dir>/lib/`, `<exe_dir>/`, `<eu_root>/lib/`, `$EUDIR/lib/`, `./lib/` e fallback do SO (com `resolve_exe_dir()`, `parent_dir()` corrigido, deduplicação e `last_ext_loader_error()`/`eujson_loader_error()`). Em `eu-json`, `doc.e` passou a fazer binding lazy (`ensure_loaded()`) com `json_available()` / `json_init()` (pré-warm automático em `json_parse_batch_parallel()`), além de TLS nativo Win32 sem `libwinpthread-1.dll` (`[EINS-013]`). Validado com `tests/t_loader_probe.e` (7/7), `CI` (`53176290520`) e `Release v0.1.4` (`53176294089`).

### `[UP-IMP-007]` `euc` rejeita `-con`/`-arch` duplicados e `euc --help` exibe códigos `<0356>::`/`<0600>::`
- **Status:** corrigido (`threaded_euphoria` commits `03c8bfd1`, `68e070e3`)
- **Alvo:** `threaded_euphoria` (core / `euc`)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:**
  - `euc -con ...` → `option 'con' must not occur more than once in the command line.` (já está em `bin/eu.cfg`).
  - `euc -arch X86_64 ...` → `option 'arch' must not occur more than once in the command line.`
  - `euc --help` imprime `<0356>::`, `<0600>::` e `Command line argument [1] requires a parameter` na descrição de `-lib-pic`.
- **Sugestão:** Tornar flags idempotentes (`-con`, `-arch`, `-gcc`) substituíveis na CLI sobre `eu.cfg` e limpar as strings de `euc --help`.
- **Resolução:** Corrigidas as descrições de `-arch` (incluindo `ARM64`), `-cc-prefix` e `-lib-pic` em `source/traninit.e` + `source/msgtext.e`; corrigidos os off-by-one em `find_next_opt()` (`ix <= length(args)`) e `validate_opt()` (`ix >= length(args)`) e adicionada deduplicação *last-occurrence-wins* (`dedupe_last_wins()`) em `source/cominit.e` para flags escalares repetidas na CLI ou conflitantes com `eu.cfg`. Validado em `linux-x64` e `windows-x64` (`tests/t_cli_tooling.e`, `docs/e2c.txt`, `docs/using_euphoria.txt`).

### `[UP-IMP-008]` `eui -c <cfg>` resolve `-i` relativo contra `cwd`, não contra o diretório do `eu.cfg`
- **Status:** corrigido (`threaded_euphoria` commits `03c8bfd1`, `68e070e3`, `87f67516`)
- **Alvo:** `threaded_euphoria` (core)
- **Versão verificada:** `v4.2.0-threaded.11` (`7c2fce3`, 2026-12-29)
- **Evidência:** Em `scripts/e2e-test.mjs`, rodar `eui -batch -test -c /tmp/eumt_p5_e2e/eu.cfg clean.ex` com `cwd=/tmp/eumt_diag_...` (onde `eu.cfg` contém `-i lib`) falhou com `<0052>:: can't find 'mathx.e'`.
- **Impacto no `eumt-lsp`:** Contornado em `src/providers/diagnostics.e` parseando `eu.cfg` e passando `-i <abs_dir>` diretamente.
- **Sugestão:** Resolver caminhos relativos `-i` dentro de um `eu.cfg` em relação à pasta do próprio `eu.cfg` (ou adicionar flag explícita para isso).
- **Resolução:** `source/pathopen.e:load_euphoria_config()` agora resolve caminhos relativos de `-i`, `-eudir`, `-c`, `-lib` e `-lib-pic` contra o diretório do próprio `eu.cfg` (`resolve_cfg_path()`), além de corrigir o typo `length(parm > 0)`. Também corrigido `include/std/filesys.e:canonical_path()` no Windows para não corromper caminhos UNC (`\\wsl.localhost\...`) com `:` inicial. Validado em `linux-x64` e `windows-x64` (`tests/t_cli_tooling.e`, `docs/installing.txt`).

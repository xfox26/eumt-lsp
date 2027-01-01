# BUGS — Registro de Bugs, Riscos e Divergências

Legenda: `[BUG-NNN]` (bug real) · `[RISK-NNN]` (risco/bloqueio) · `[DIFF-NNN]` (divergência entre `SPEC_INITIAL.md` e o código real do ecossistema).

---

### `[DIFF-001]` Tags `.eup` em `SPEC_INITIAL.md` diferem do `eu-web` real
- **Status:** resolvido (`[ADR-005]`) — seguir apenas tags reais do `eu-web` (`<%`, `<%=`, `<%==`, `<%@ include %>`)
- **Descoberto em:** 2027-01-01
- **Evidência:** `/home/doug/eu-web/include/ext/web/compiler.e` (linhas 5–8, 154, 331–405)
- **Detalhes:**
  - `SPEC_INITIAL.md` menciona: `<% ... %>`, `<%= ... %>`, `<%- ... %>`, `<%# ... %>`.
  - O compilador real do `eu-web` implementa:
    - `<% code %>` — código Euphoria direto
    - `<%= expr %>` — saída com escape HTML (`res_write_escaped`)
    - `<%== expr %>` — saída raw sem escape (`res_write`)
    - `<%@ include "relative/path.eup" %>` — include estático com detecção de ciclo
  - **Não** existem `<%-` nem `<%#` no `compiler.e` atual.
- **Impacto:** Afeta `eup_virtual.e` (`eumt-lsp`) e `euphoriamt-eup.tmLanguage.json` (`eumt-vscode`).
- **Ação recomendada:** Suportar os 4 formatos reais do `eu-web` (`<%`, `<%=`, `<%==`, `<%@ include %>`) e confirmar se `<%#` / `<%-` devem ser ignorados ou aceitos como bônus.

### `[DIFF-002]` `try`/`catch`/`finally`/`throw` não são keywords em `threaded_euphoria`
- **Status:** resolvido (`[ADR-006]`) — alinhar estritamente com `threadEU/source/keylist.e`
- **Descoberto em:** 2027-01-01
- **Evidência:** `/home/doug/threadEU/source/keylist.e` (linhas 28–70)
- **Detalhes:**
  - `SPEC_INITIAL.md` pede para destacar `try`, `catch`, `finally`, `throw` como keywords do Euphoria MT.
  - Em `threadEU/source/keylist.e`, nenhuma dessas 4 palavras existe como keyword; o isolamento de erros é feito via biblioteca `std/try.e` (`try_call` / `try_proc`).
  - Por outro lado, `keylist.e` possui keywords omitidas na spec: `entry`, `break`, `retry`, `continue`, `exit`, `label`, `goto`, `routine`, `deprecate`.
- **Impacto:** Afeta `euphoriamt.tmLanguage.json`, snippets (`try`) e `lexer.e` (`eumt-lsp`).
- **Ação recomendada:** Usar exatamente `threadEU/source/keylist.e` como fonte de verdade (plus `namespace` — verificar em `scanner.e`) e snippets para `std/try.e` (`try_call`/`try_proc`).

### `[DIFF-003]` Nome do diretório raiz (`eumt-ide/` vs `eumt-lsp/`) e versão do runtime
- **Status:** resolvido (`[ADR-008]`) — Opção C (servidor na raiz, extensão em `editors/vscode/`)
- **Descoberto em:** 2027-01-01
- **Detalhes:**
  - `SPEC_INITIAL.md` ilustra o monorepo como `eumt-ide/` e cita `Euphoria MT 1.0.0`.
  - O workspace atual e o repositório GitHub são `eumt-lsp/`, e o runtime instalado localmente reporta `Threaded Euphoria Interpreter v4.2.0-threaded.11 release` (`7c2fce3`, 2026-12-29).
- **Decisão:** Adotada Opção C (`eu.cfg`, `src/`, `tests/` na raiz e `editors/vscode/` para a extensão VS Code).

### `[RISK-001]` Node.js / npm / vsce ausentes no ambiente WSL2
- **Status:** resolvido (`[ADR-007]`) — instalados `nvm v0.42.0`, Node.js `v26.15.1` (LTS) e `npm 11.21.3` em `~/.nvm`
- **Descoberto em:** 2027-01-01
- **Evidência:** `node: command not found`, `npm: command not found`, `/mnt/c/Program Files/nodejs` inexistente.
- **Impacto:** Os JSONs da Fase 1 (TextMate/snippets/`language-configuration.json`) podem ser escritos sem Node, mas compilar `src/*.ts` (`tsc`/`esbuild`), rodar testes unitários TS (`exerr.ts`) e empacotar `.vsix` (`vsce`) exigem Node.js/npm.
- **Ação recomendada:** Instalar Node.js LTS (ex.: via `nvm`) no WSL2 ou informar o caminho caso esteja instalado em outro local.

### `[RISK-002]` Uso de `std/map.e` em `res_json` / handles entre threads
- **Status:** monitoramento (lição importada de `eu-web`)
- **Evidência:** `/home/doug/eu-web/AGENTS.md` e `/home/doug/eu-ecosystem/INSIGHTS_SHARED.md`
- **Detalhes:** Handles de `std/map.e` são índices inteiros em `eumem:ram_space` e **não** devem atravessar fronteiras `thread_create()` / `try_call()`. No `workspace_index.e`, sempre trocar sequências planas (ou snapshots `shared_freeze()`).

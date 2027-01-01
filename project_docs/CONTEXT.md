# CONTEXT — `eumt-lsp`

> Resumo técnico de alto sinal para onboarding imediato de agentes de IA.

## 1. Visão Geral

- **Monorepo (Opção C, `[ADR-008]`):** `/home/doug/eumt-lsp` (remoto: `https://github.com/xfox26/eumt-lsp`, branch `master`, licença MIT).
- **Subprojetos planejados:**
  - Raiz (`eu.cfg`, `src/`, `tests/`) — Servidor LSP 3.17 multi-thread em **Euphoria MT** (`stdio` JSON-RPC 2.0).
  - `editors/vscode/` — Extensão leve em **TypeScript** para VS Code / VSCodium / Antigravity / Cursor.
- **Idioma de resposta ao usuário:** Português.
- **Identidade Git:** `Douglas Pereira <xfox26@gmail.com>`.

## 2. Ambiente Verificado (2027-01-01)

- **SO:** Linux (WSL2).
- **Euphoria MT (`eui`/`euc`/`eub`/`eubind`/`eushroud`/`eutest`):**
  - Caminho: `/home/doug/.local/bin/*` → `/home/doug/.local/opt/threaded-euphoria-4.2.0-linux-x64/bin/*`
  - Versão: `Threaded Euphoria Interpreter v4.2.0-threaded.11 release` (64-bit Linux, Revision Date `2026-12-29`, Id `7c2fce3`).
  - Config padrão (`bin/eu.cfg`): `[translate] -arch X86_64 -gcc -con` (paths de `include`/`lib`/`eudir` auto-resolvidos).
- **Extensões instaladas no bundle (`include/ext/`):** `audio`, `crypto`, `eulibcurl`, `image`, `json`, `lvgl`, `mqtt`, `sqlite`, `web`.
- **Repositórios irmãos disponíveis localmente em `/home/doug/`:**
  - `/home/doug/threadEU` — código-fonte do `threaded_euphoria` (ex.: `source/keylist.e`, `include/std/thread.e`, `include/std/try.e`).
  - `/home/doug/eu-web` — implementação real de `.eup` (`include/ext/web/compiler.e`).
  - `/home/doug/eu-json` — implementação real de `eu-json` (`include/ext/json/json.e`, `doc.e`, `codec.e`, `json_threaded.e`, `loader.e`).
  - `/home/doug/eu-ecosystem` — padrões cross-repo (`INSIGHTS_SHARED.md`, `CI_MATRIX.md`, `BUGS_AND_RISKS.md`).
- **GitHub CLI (`gh`):** autenticado como `xfox26` (scopes: `gist`, `read:org`, `repo`, `workflow`).
- **Node.js / npm / npx:** instalados via `nvm v0.42.0` (`~/.nvm`):
  - Node `v26.15.1` (LTS, alias `default`), `npm v11.21.3`, `npx v11.21.3`.
  - Em shells não-interativos de agentes, carregar `export NVM_DIR="$HOME/.nvm" && . "$NVM_DIR/nvm.sh"` antes de rodar `node`/`npm`/`npx`.
  - Dependências de build (`typescript`, `@vscode/vsce`, `vscode-languageclient`, etc.) serão instaladas localmente em `editors/vscode/package.json` ao iniciar a Fase 1/2.

## 3. Pontos de Atenção do Ecossistema (`eu-ecosystem`)

- `[EINS-003]` Windows `eui.exe`/`euc.exe` exigem `-batch </dev/null` e caminhos relativos no WSL2.
- `[EINS-006]` `thread_create()` faz snapshot de globais da thread principal.
- `[EINS-009]` WSL2 tem ~3.8 GiB RAM + 1 GiB swap → limitar builds paralelos a `-j2`.
- `[EINS-010]` `std/thread.e`: `chan_create`, `chan_send`, `chan_recv`, `chan_try_recv`, `chan_select`, `pool_create`, `pool_map`, `shared_freeze`.
- `[EINS-011]` `std/dll.e`: `C_SIZE_T` é 32-bit no Windows x64 (`C_ULONG`); usar `C_POINTER` em `BITS64`.
- `[EINS-015]` `cancel_token` (`cancel_create` / `cancel_is_set` / `cancel_destroy`) nativo em `std/thread.e`.
- Não retornar handles `std/map.e` entre threads (`thread_create` / `try_call`).
- Não passar bytes `\0` em `sprintf("%s", ...)` — concatenar com `&`.

## 4. Comandos Úteis

```bash
# Versão do runtime
eui -v

# Verificar sintaxe/parse de um arquivo Euphoria
eui -test caminho/arquivo.ex

# Rodar testes Euphoria
eutest ...

# Verificar repo remoto
gh repo view xfox26/eumt-lsp
```

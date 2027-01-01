# DECISIONS — Registro de Decisões de Arquitetura (ADR)

Formato: `[ADR-NNN] Título` — Data, Status (`proposta` | `aceita` | `rejeitada` | `substituída`), Contexto, Decisão e Consequências.

---

### `[ADR-001]` Arquitetura desacoplada em monorepo (`eumt-lsp/` + `eumt-vscode/`)
- **Data:** 2027-01-01
- **Status:** aceita (definida em `SPEC_INITIAL.md`)
- **Contexto:** Queremos inteligência de linguagem reaproveitável fora do VS Code (Neovim, Zed, Helix, futura IDE nativa) e 100% cross-platform (Windows + Linux).
- **Decisão:** Manter toda a análise léxica/sintática, indexação e provedores LSP em **Euphoria MT** (`eumt-lsp/`), e manter `eumt-vscode/` como extensão fina em TypeScript (gramáticas TextMate, client LSP, runner e parser de `ex.err`).
- **Consequências:** Dogfooding real de Euphoria MT; client VS Code simples; build duplo (Euphoria `euc` + TypeScript `tsc`/`vsce`).

### `[ADR-002]` Pasta `project_docs/` unificada + `AGENTS.md` (com symlinks `CLAUDE.md`/`GEMINI.md`)
- **Data:** 2027-01-01
- **Status:** aceita
- **Contexto:** O usuário pediu documentação de controle própria no workspace para coordenar múltiplos agentes de IA (bugs, walkthrough, decisões e notas).
- **Decisão:** Adotar `AGENTS.md` na raiz (com symlinks `CLAUDE.md` e `GEMINI.md`) e `project_docs/` com arquivos objetivos inspirados no padrão de `threadEU`, mantendo uma cópia de referência `SPEC_INITIAL.md` dentro do repo.
- **Consequências:** Qualquer agente que entre no repositório tem onboarding imediato sem depender do arquivo em `D:\`.

### `[ADR-003]` Uso de `ext/json` (`eu-json`) atrás de adaptador modular
- **Data:** 2027-01-01
- **Status:** aceita
- **Contexto:** `ext/json` (`eu-json`, baseado em `yyjson`) já está instalado no bundle local do `threaded_euphoria`, mas exige `libeujson.so`/`eujson.dll` em runtime (o que poderia limitar uso futuro sem bundle).
- **Decisão:** Usar `ext/json/json.e` isolado atrás de um módulo adaptador fino (ex.: `src/json_adapter.e`) expondo apenas as operações de `json_decode` / `json_encode` / helpers necessários ao `rpc.e`.
- **Consequências:** Desempenho imediato com `eu-json` e troca limpa para implementação em Euphoria puro no futuro, se necessário, sem alterar `rpc.e` nem os provedores LSP.

### `[ADR-004]` Branch padrão `master` e repositório público `xfox26/eumt-lsp`
- **Data:** 2027-01-01
- **Status:** aceita (pode ser revisada junto com layout/licença)
- **Contexto:** Todos os 13 repositórios existentes de `xfox26` são públicos e o `git config` local define `init.defaultbranch=master`.
- **Decisão:** Criado `https://github.com/xfox26/eumt-lsp` como repositório público com branch padrão `master`.

### `[ADR-005]` Tags `.eup` alinhadas exatamente ao `eu-web` real
- **Data:** 2027-01-01
- **Status:** aceita
- **Contexto:** Divergência `[DIFF-001]` entre `SPEC_INITIAL.md` (`<%-`, `<%#`) e `eu-web/include/ext/web/compiler.e`.
- **Decisão:** Suportar apenas as 4 tags reais do `eu-web`: `<% ... %>`, `<%= ... %>`, `<%== ... %>` e `<%@ include "..." %>`. Comentários em template como `<%--comentario%>` são apenas tags `<% ... %>` contendo um comentário Euphoria `--`. Não adicionar `<%-` nem `<%#`.
- **Consequências:** Paridade 100% entre `eu-web`, `eup_virtual.e` e `euphoriamt-eup.tmLanguage.json`.

### `[ADR-006]` Keywords e built-ins alinhados a `threadEU/source/keylist.e`
- **Data:** 2027-01-01
- **Status:** aceita
- **Contexto:** Divergência `[DIFF-002]` (`try`/`catch`/`finally`/`throw` não são keywords do compilador/interpretador).
- **Decisão:** Usar `threadEU/source/keylist.e` como fonte autoritativa para gramática TextMate, `lexer.e` e `builtins_db.e`. Oferecer snippet para isolamento de erro via `std/try.e` (`try_call`/`try_proc`).
- **Consequências:** Evita falsos destaques de sintaxe e mantém o lexer/DB sincronizado com o runtime real.

### `[ADR-007]` Toolchain Node.js gerenciada via `nvm` no WSL2
- **Data:** 2027-01-01
- **Status:** aceita
- **Contexto:** `[RISK-001]` — Node.js/npm não estavam disponíveis no WSL2.
- **Decisão:** Instalado `nvm v0.42.0` em `~/.nvm` com Node.js LTS `v26.15.1` (`npm 11.21.3`) como default. Pacotes de build (`typescript`, `@vscode/vsce`, etc.) devem ficar como `devDependencies` em `editors/vscode/`.
- **Consequências:** Zero uso de `sudo`, versões reproduzíveis e isoladas por usuário.

### `[ADR-008]` Layout Opção C — raiz achatada (`src/`, `tests/`, `eu.cfg`) + `editors/vscode/`
- **Data:** 2027-01-01
- **Status:** aceita
- **Contexto:** `[DIFF-003]` — evitar redundância `eumt-lsp/eumt-lsp/` mantendo monorepo atômico e compatibilidade total com VS Code Marketplace, Open VSX, Neovim, Zed e Helix.
- **Decisão:** O servidor LSP vive diretamente na raiz (`eu.cfg`, `src/`, `tests/`), e a extensão VS Code vive em `editors/vscode/`. Mesmo padrão adotado por `rust-analyzer`, `clangd`, `zls` e `pyright`.
- **Consequências:**
  - Não atrapalha distribuição: `vsce package` / `vsce publish` / `ovsx publish` rodam dentro de `editors/vscode/` (empacotando apenas `editors/vscode/`, com `LICENSE` e `README.md` próprios ou copiados no script de build).
  - Outros editores (Neovim/Zed/Helix) apontam direto para a raiz do repo/binário.
  - Em builds empacotados por plataforma, o binário `eumt-lsp` compilado é copiado para `editors/vscode/bin/`.

### `[ADR-009]` Licença MIT (`Copyright (c) 2027 Douglas Pereira`)
- **Data:** 2027-01-01
- **Status:** aceita
- **Contexto:** Alinhamento com o ecossistema (`eu-web` é MIT; `threaded_euphoria` é estilo MIT/BSD) e máxima adoção em editores/Marketplaces.
- **Decisão:** Adotar licença **MIT** no arquivo `/LICENSE` (e replicar em `editors/vscode/LICENSE` ao empacotar a extensão).

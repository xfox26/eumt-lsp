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

### `[ADR-003]` Uso de `eu-json` vs JSON puro no `eumt-lsp`
- **Data:** 2027-01-01
- **Status:** proposta (aguardando confirmação do usuário)
- **Contexto:** `ext/json` (`eu-json`, baseado em `yyjson`) já está instalado no bundle local do `threaded_euphoria`, mas exige `libeujson.so`/`eujson.dll` em runtime caso não seja embutido ou caso o usuário rode sob OpenEuphoria 4.2 vanilla.
- **Alternativas:**
  - (A) Usar `ext/json/json.e` diretamente (mais rápido, já disponível no ecossistema, segue a spec inicial).
  - (B) Implementar parser/serializer JSON mínimo em Euphoria puro (zero dependência nativa, roda até em OE 4.2 vanilla sem bundle).
  - (C) Começar com `ext/json` em `eumt-lsp` (e decidir portabilidade standalone depois).
- **Decisão:** Pendente de resposta do usuário.

### `[ADR-004]` Branch padrão `master` e repositório público `xfox26/eumt-lsp`
- **Data:** 2027-01-01
- **Status:** aceita (pode ser alterada para privada se o usuário preferir)
- **Contexto:** Todos os 13 repositórios existentes de `xfox26` são públicos e o `git config` local define `init.defaultbranch=master`.
- **Decisão:** Criado `https://github.com/xfox26/eumt-lsp` como repositório público com branch padrão `master`.

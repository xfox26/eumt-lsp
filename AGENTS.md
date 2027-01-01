# AGENTS.md — `eumt-lsp` (Euphoria MT LSP + VS Code Extension)

> **Escopo:** Instruções permanentes para todos os agentes de IA (Antigravity, Gemini CLI, Claude Code, Codex, Cursor, etc.) operando neste repositório.

## 1. Missão do Projeto

- **Repositório:** `https://github.com/xfox26/eumt-lsp` (branch padrão: `master`).
- **Objetivo:** Arquitetar e implementar o ambiente oficial de desenvolvimento para **Threaded Euphoria** (`threaded_euphoria` v4.2.0-threaded.x, com compatibilidade para OpenEuphoria 4.2 vanilla), em monorepo com raiz achatada (Opção C, `[ADR-008]`):
  1. **Raiz (`eu.cfg`, `src/`, `tests/`)** — Core Language Server Protocol (LSP 3.17) multi-thread escrito em **Euphoria MT** (neutro de OS, reaproveitável em VS Code, Neovim, Zed, Helix, etc.).
  2. **`editors/vscode/`** — Extensão leve em **TypeScript** para VS Code / VSCodium / Antigravity / Cursor (gramáticas TextMate, client LSP, runner `eui`/`euc` e captura automática de `ex.err`).
- **Especificação original:** [project_docs/SPEC_INITIAL.md](project_docs/SPEC_INITIAL.md).

## 2. Protocolo Obrigatório de Início de Sessão

Antes de planejar ou editar código em qualquer nova sessão, **SEMPRE** leia:
1. [project_docs/CONTEXT.md](project_docs/CONTEXT.md) — resumo técnico, ambiente, toolchains e regras críticas.
2. [project_docs/STATE.json](project_docs/STATE.json) — estado atual, fase ativa, bloqueios e dúvidas em aberto.
3. [project_docs/ROADMAP.md](project_docs/ROADMAP.md) — fases e checklist de progresso.
4. [project_docs/BUGS.md](project_docs/BUGS.md) — bugs, riscos e divergências conhecidas.
5. [project_docs/INSIGHTS.md](project_docs/INSIGHTS.md) — descobertas técnicas verificadas (`[INS-NNN]`).

## 3. Protocolo de Atualização de `project_docs/`

Toda mudança relevante, bug encontrado, decisão arquitetural ou validação DEVE ser registrada em `project_docs/`:
- **`project_docs/DECISIONS.md`** — ADRs numerados (`[ADR-NNN]`) para escolhas de arquitetura e design.
- **`project_docs/BUGS.md`** — Bugs/riscos/divergências (`[BUG-NNN]`, `[RISK-NNN]`, `[DIFF-NNN]`) com status e mitigação.
- **`project_docs/INSIGHTS.md`** — Descobertas verificadas (`[INS-NNN]`) com caminhos de arquivo e evidência.
- **`project_docs/WALKTHROUGH.md`** — Registro cronológico de passos executados, comandos de teste e resultados.
- **`project_docs/STATE.json`** — Snapshot estruturado atualizado ao concluir cada etapa/fase.
- **`project_docs/ROADMAP.md`** — Marcar checkboxes à medida que os itens forem validados.
- **`project_docs/CHANGELOG.jsonl`** — Log JSON Lines *append-only* sincronizado com os commits.
- **`project_docs/UPSTREAM_FEEDBACK.md`** — **OBRIGATÓRIO:** registrar qualquer **bug upstream** (`[UP-BUG-NNN]`) ou **melhoria upstream** (`[UP-IMP-NNN]` — novas adições, APIs, performance, ergonomia para tooling) encontrado no `threaded_euphoria` core ou nas libs do bundle (`eu-json`, `eu-web`, `eu-sqlite`, etc.), pronto para repasse ao agente responsável.

## 4. Regras de Git & Commits

- **Identidade Git:** `Douglas Pereira <xfox26@gmail.com>`.
- **Branch padrão:** `master`.
- **Commits:** usar Conventional Commits (`docs:`, `chore:`, `feat:`, `fix:`, `refactor:`, `test:`, `build:`, `perf:`).
- **Nunca commitar:** `node_modules/`, `out/`, `*.vsix`, `ex.err`, `*.log`, binários compilados temporários, `.eup_cache/`, `build/`.

## 5. Restrições Técnicas Críticas

- **Plataformas obrigatórias:** Windows (x64) e Linux (x64/arm64). Normalizar separadores (`\` vs `/`) e URIs `file:///`.
- **WSL2:** respeitar limite de ~3.8 GiB RAM + 1 GiB swap — usar `-j2` e `USE_CCACHE=1` em builds C / `euc`.
- **Windows `.exe` sob WSL2 interop:** sempre passar `-batch </dev/null` e usar caminhos relativos (sem `/` inicial).
- **LSP I/O binário estrito:** `Content-Length` conta **bytes** (não caracteres), separador `\r\n\r\n`. Nunca escrever logs em `stdout` (apenas `stderr` ou `--log <path>`). No Windows, garantir `stdin`/`stdout` em modo binário (`_setmode`).
- **Threaded Euphoria:**
  - Não usar `{} = func(...)` (suporta descarte direto de retorno).
  - Não passar bytes `\0` em `sprintf("%s", ...)` (concatenar com `&`).
  - Não retornar handles `std/map.e` entre threads (`thread_create` / `try_call`).
  - Referência adicional do ecossistema: `/home/doug/eu-ecosystem/INSIGHTS_SHARED.md`.

## 6. Comunicação

- Responder ao usuário em **Português** (salvo pedido em contrário).
- Manter arquivos de controle em `project_docs/` objetivos, factuais e com caminhos/evidências verificadas.

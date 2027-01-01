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

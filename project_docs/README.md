# Documentação de Controle do Projeto (`project_docs/`)

Esta pasta centraliza todo o conhecimento operacional do projeto **`eumt-lsp`** para coordenação entre agentes de IA e humanos.

## Índice

| Arquivo | Finalidade | Quando Atualizar |
| :--- | :--- | :--- |
| [SPEC_INITIAL.md](SPEC_INITIAL.md) | Cópia fiel do prompt/especificação inicial (`D:\prompt_inicial_eumt_lsp_vscode.md`) | Somente referência (não editar) |
| [CONTEXT.md](CONTEXT.md) | Onboarding rápido: missão, ambiente verificado, toolchains, comandos e convenções | Quando o ambiente ou arquitetura base mudar |
| [STATE.json](STATE.json) | Snapshot legível por máquina: fase atual, bloqueios, dúvidas abertas e fatos do ambiente | A cada transição de etapa/fase ou resolução de dúvida |
| [ROADMAP.md](ROADMAP.md) | Plano em fases (Fases 0 a 5) com checklists de entregáveis | Ao concluir ou reordenar tarefas |
| [DECISIONS.md](DECISIONS.md) | Registro de Decisões de Arquitetura (`[ADR-NNN]`) | Sempre que uma decisão técnica relevante for tomada |
| [BUGS.md](BUGS.md) | Registro de bugs, riscos e divergências entre spec e código real (`[BUG-NNN]`, `[RISK-NNN]`, `[DIFF-NNN]`) | Sempre que encontrar, investigar ou corrigir um problema |
| [INSIGHTS.md](INSIGHTS.md) | Descobertas técnicas verificadas (`[INS-NNN]`) com evidências | Ao descobrir comportamentos sutis de runtime, libs ou ferramentas |
| [WALKTHROUGH.md](WALKTHROUGH.md) | Diário cronológico de execução, validações, testes e resultados | Ao final de cada sessão ou entrega |
| [CHANGELOG.jsonl](CHANGELOG.jsonl) | Log *append-only* em JSON Lines sincronizado com os commits | A cada commit relevante |
| [UPSTREAM_FEEDBACK.md](UPSTREAM_FEEDBACK.md) | Bugs e melhorias upstream (`threaded_euphoria` core e libs do bundle) para envio ao agente correspondente | Sempre que detectar bug, limitação ou melhoria upstream |

## Convenções de ID

- `[ADR-NNN]` — Decisão de arquitetura em `DECISIONS.md`
- `[BUG-NNN]` — Bug confirmado em `BUGS.md`
- `[RISK-NNN]` — Risco técnico ou bloqueio ambiental em `BUGS.md`
- `[DIFF-NNN]` — Divergência entre a especificação inicial e os repositórios reais em `BUGS.md`
- `[INS-NNN]` — Insight técnico verificado em `INSIGHTS.md`
- `[UP-BUG-NNN]` / `[UP-IMP-NNN]` — Bug ou melhoria upstream em `UPSTREAM_FEEDBACK.md`

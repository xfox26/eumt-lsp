# eumt-lsp

Ambiente oficial de desenvolvimento para **Threaded Euphoria** (`threaded_euphoria` v4.2.0-threaded.x, com compatibilidade para OpenEuphoria 4.2 vanilla).

> **Status:** Fase 2 concluída (`editors/vscode/` runner + parser de `ex.err` + testes unitários) — pronto para Fase 3 (core `eumt-lsp` na raiz).

## Estrutura Atual (Monorepo — Opção C)

```text
eumt-lsp/
├── AGENTS.md           # Regras permanentes e protocolo para agentes de IA
├── LICENSE             # Licença MIT
├── project_docs/       # Documentação de controle (inclui UPSTREAM_FEEDBACK.md)
├── eu.cfg              # Configuração do servidor LSP (a criar na Fase 3)
├── src/                # Servidor LSP 3.17 multi-thread em Euphoria MT (a criar nas Fases 3–4)
├── tests/              # Suíte de testes do servidor LSP (a criar na Fase 3)
└── editors/
    └── vscode/         # Extensão VS Code / VSCodium / Antigravity / Cursor (Fases 1–2 concluídas)
```

## Documentação de Controle

Consulte [project_docs/README.md](project_docs/README.md) para o índice completo.

## Licença

[MIT](LICENSE) — Douglas Pereira.

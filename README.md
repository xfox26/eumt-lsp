# eumt-lsp

Ambiente oficial de desenvolvimento para **Threaded Euphoria** (`threaded_euphoria` v4.2.0-threaded.x, com compatibilidade para OpenEuphoria 4.2 vanilla).

> **Status:** Fase 0 concluída — pronto para iniciar a Fase 1 (`editors/vscode/`).

## Estrutura Planejada (Monorepo — Opção C)

```text
eumt-lsp/
├── AGENTS.md           # Regras permanentes e protocolo para agentes de IA
├── LICENSE             # Licença MIT
├── project_docs/       # Documentação de controle (contexto, estado, decisões, bugs, walkthrough)
├── eu.cfg              # Configuração do servidor LSP (a criar na Fase 3)
├── src/                # Servidor LSP 3.17 multi-thread em Euphoria MT (a criar nas Fases 3–4)
├── tests/              # Suíte de testes do servidor LSP (a criar na Fase 3)
└── editors/
    └── vscode/         # Extensão VS Code / VSCodium / Antigravity / Cursor (a criar nas Fases 1–2)
```

## Documentação de Controle

Consulte [project_docs/README.md](project_docs/README.md) para o índice completo.

## Licença

[MIT](LICENSE) — Douglas Pereira.

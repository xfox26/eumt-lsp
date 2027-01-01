# eumt-lsp

Ambiente oficial de desenvolvimento para **Threaded Euphoria** (`threaded_euphoria` v4.2.0-threaded.x, com compatibilidade para OpenEuphoria 4.2 vanilla).

> **Status:** Fase 3 concluída (core `eumt-lsp` em Euphoria MT + suíte `eutest` + smoke test stdio JSON-RPC) — pronto para Fase 4 (indexação multi-thread, provedores LSP e integração no VS Code).

## Estrutura Atual (Monorepo — Opção C)

```text
eumt-lsp/
├── AGENTS.md           # Regras permanentes e protocolo para agentes de IA
├── LICENSE             # Licença MIT
├── project_docs/       # Documentação de controle (inclui UPSTREAM_FEEDBACK.md)
├── eu.cfg              # Configuração do servidor LSP (`-i src`)
├── src/                # Core LSP 3.17 em Euphoria MT (Fase 3 concluída; provedores na Fase 4)
├── tests/              # Suíte `eutest` (3/3 passando)
└── editors/
    └── vscode/         # Extensão VS Code / VSCodium / Antigravity / Cursor (Fases 1–2 concluídas)
```

## Documentação de Controle

Consulte [project_docs/README.md](project_docs/README.md) para o índice completo.

## Licença

[MIT](LICENSE) — Douglas Pereira.

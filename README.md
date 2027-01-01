# eumt-lsp

Ambiente oficial de desenvolvimento para **Threaded Euphoria** (`threaded_euphoria` v4.2.0-threaded.x, com compatibilidade para OpenEuphoria 4.2 vanilla).

> **Status:** Fase 4 concluída (indexação multi-thread, 5 provedores LSP, `publishDiagnostics` assíncrono e `vscode-languageclient` integrados) — pronto para Fase 5 (build `euc`, empacotamento `.vsix` e testes end-to-end finais).

## Estrutura Atual (Monorepo — Opção C)

```text
eumt-lsp/
├── AGENTS.md           # Regras permanentes e protocolo para agentes de IA
├── LICENSE             # Licença MIT
├── project_docs/       # Documentação de controle (inclui UPSTREAM_FEEDBACK.md)
├── eu.cfg              # Configuração do servidor LSP (`-i src`)
├── src/                # Servidor LSP 3.17 multi-thread em Euphoria MT (Fases 3–4 concluídas)
│   └── providers/      # completion, signature, hover, navigation, diagnostics
├── tests/              # Suíte `eutest` (4/4 passando)
└── editors/
    └── vscode/         # Extensão VS Code com TextMate, runner, ex.err e LanguageClient
```

## Documentação de Controle

Consulte [project_docs/README.md](project_docs/README.md) para o índice completo.

## Licença

[MIT](LICENSE) — Douglas Pereira.

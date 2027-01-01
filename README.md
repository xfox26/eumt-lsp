# eumt-lsp

Ambiente oficial de desenvolvimento para **Threaded Euphoria** (`threaded_euphoria` v4.2.0-threaded.x, com compatibilidade para OpenEuphoria 4.2 vanilla).

> **Status:** **Fases 0–5 concluídas** — binários nativos `linux-x64` (864 KB) e `windows-x64` (1,5 MB) compilados e validados, `.vsix` empacotado (964 KB), 8 itens de feedback upstream registrados em [UPSTREAM_FEEDBACK.md](project_docs/UPSTREAM_FEEDBACK.md).

## Estrutura Atual (Monorepo — Opção C)

```text
eumt-lsp/
├── AGENTS.md           # Regras permanentes e protocolo para agentes de IA
├── LICENSE             # Licença MIT
├── project_docs/       # Documentação de controle (inclui UPSTREAM_FEEDBACK.md)
├── scripts/            # build-lsp.sh, build-vsix.sh, e2e-test.mjs
├── eu.cfg              # Configuração do servidor LSP (`-i src`)
├── src/                # Servidor LSP 3.17 multi-thread em Euphoria MT
│   └── providers/      # completion, signature, hover, navigation, diagnostics
├── tests/              # Suíte `eutest` (4/4 passando)
└── editors/
    └── vscode/         # Extensão VS Code (TextMate, runner, ex.err, LanguageClient, .vsix)
```

## Build & Testes

```bash
# Testes do servidor LSP
eutest -verbose tests/test_*.ex

# Compilar servidor LSP (Linux e Windows x64)
./scripts/build-lsp.sh --platform linux-x64 --stage-vscode
./scripts/build-lsp.sh --platform windows-x64

# E2E completo (binário compilado ou interpretado)
node scripts/e2e-test.mjs ./build/linux-x64/eumt-lsp

# Empacotar extensão VS Code (.vsix)
./scripts/build-vsix.sh
```

## Documentação de Controle

Consulte [project_docs/README.md](project_docs/README.md) para o índice completo.

## Licença

[MIT](LICENSE) — Douglas Pereira.

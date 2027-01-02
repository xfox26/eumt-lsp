# eumt-lsp

[![CI](https://github.com/xfox26/eumt-lsp/actions/workflows/ci.yml/badge.svg)](https://github.com/xfox26/eumt-lsp/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/xfox26/eumt-lsp)](https://github.com/xfox26/eumt-lsp/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Official development environment for **[Euphoria MT](https://github.com/xfox26/EuphoriaMT) (`v1.0.0`)** and **OpenEuphoria 4.2**:

1. **Core LSP 3.17 Server (`src/`)** — Multi-threaded Language Server Protocol server written in **Euphoria MT** itself (cross-platform Linux & Windows, reusable in VS Code, Neovim, Zed, Helix, etc.).
2. **VS Code Extension (`editors/vscode/`)** — Thin TypeScript client for **VS Code**, **VSCodium**, **Antigravity**, and **Cursor** with TextMate grammars (`.e`/`.ex`/`.eup`), quick runner (`eui`/`euc`), and automatic `ex.err` capture & jump-to-error navigation.

---

## How It Works

```text
VS Code / Neovim / Zed / Helix
        │  JSON-RPC 2.0 over binary stdio (Content-Length in bytes, \r\n\r\n)
        ▼
┌─────────────────────────────────────────────────────────────────────────┐
│ eumt-lsp (native Euphoria MT binary, < 1 MB)                            │
│  ├─ rpc.e              Binary stdio (std/io.e:set_binary_mode) + mutex  │
│  ├─ json_adapter.e     Modular wrapper over eu-json Layer 2 (no map)    │
│  ├─ uri.e / config.e   Cross-platform file:/// URIs, eu.cfg & EUINC     │
│  ├─ eup_virtual.e      1:1 masking via eu-web's web_tokenize_eup()      │
│  ├─ lexer.e / parser.e Resilient tokenizer, symbols, locals & docblocks │
│  ├─ builtins_db.e      4 types + 95 built-ins (keylist.e parity)        │
│  ├─ workspace_index.e  Background OS thread indexer (channel snapshots) │
│  └─ providers/         completion, signature, hover, navigation, diag   │
└─────────────────────────────────────────────────────────────────────────┘
```

- **Thread safety by design:** Cross-thread snapshots and JSON-RPC trees use pure Euphoria sequences (`eu-json` Layer 2 typed — zero `std/map.e` handles crossing thread boundaries). Writes to `stdout` and logs are serialized by `std/thread.e` mutexes so background workers publish `textDocument/publishDiagnostics` immediately.
- **Native `.eup` template support (`eu-web`):** Reuses `ext/web/compiler.e:web_tokenize_eup()` to mask HTML and tag delimiters with spaces while preserving every `\r`/`\n` and byte length — delivering 1:1 `(line, character)` coordinates for completion, hover, signature help, and `F12` inside `<% %>`, `<%= %>`, `<%== %>`, and `<%@ include "..." %>` tags, while keeping raw HTML clean.
- **Live diagnostics without workspace clutter:** Runs `eui -batch -test -no-exerr -json -c <eu.cfg> <file>` on a background worker thread, parsing structured JSON Lines directly (with text fallback for vanilla OpenEuphoria 4.2).
- **Zero-config native libraries:** `eu-json` (`libeujson.so` / `eujson.dll`) is loaded lazily from `<exe_dir>/lib/` — `--version` runs even without the shared library, and platform-specific `.vsix` packages bundle both binary and `lib/`.

---

## Features

### Editor Intelligence (`eumt-lsp`)
- **Autocomplete (`textDocument/completion`)** — Triggered on `:`, `.`, or prefix: built-ins, keywords, active-routine locals, current-file symbols, imported modules (follows 1 level of `public include` re-exports), `ns:` namespace filtering (exported symbols only), and `.eup` HTML region guard.
- **Signature Help (`textDocument/signatureHelp`)** — Triggered on `(`, `,`: tracks nested `()`, `[]`, `{}`, strings, and comments to highlight the exact `activeParameter` even in nested calls like `foo(bar(1, 2), |)`.
- **Hover (`textDocument/hover`)** — Formatted `euphoriamt` signature block, `--**` docblocks, and source filename.
- **Navigation** — Go to Definition (`F12`) for symbols, `include` paths, and `.eup` `<%@ include %>` directives; Find References; Document Outline (`documentSymbol`).
- **Diagnostics** — Background `eui -batch -test -no-exerr -json` checks on open/save (`.e`, `.ex`, `.exw`, `.exu`, `.eu`).

### VS Code Extension (`editors/vscode/`)
- **Syntax Highlighting (TextMate)**
  - `source.euphoriamt` (`.e`, `.ex`, `.exw`, `.exu`, `.eu`) — verified directly against `eui --dump-builtins` (44 keywords + 2 contextual `as`/`namespace`, 4 types, 95 built-ins), nested `/* ... */` comments, `--**` docblocks, raw strings (`"""..."""`, `` `...` ``), byte strings (`x"..."`, `b"..."`), `#`/`0x`/`0b`/`0t`/`0d` numbers with `_`, and `ns:member` access.
  - `text.html.eup` (`.eup`) — extends HTML with `<% %>`, `<%= %>`, `<%== %>`, and `<%@ include "..." %>`, plus a TextMate injection grammar for expressions inside HTML attributes (`<a href="<%= url %>">`).
- **Quick Runner & Automatic `ex.err` Capture**
  - `F5` / `Ctrl+Shift+R`: Run the current file with `eui -batch`, capture stdout/stderr in the **Euphoria MT** Output channel, parse `ex.err` (Windows `C:\`, `D:/`, UNC, Linux `/`, relative paths, `<NNNN>::` codes, caret column, full multi-level call stack), publish diagnostics to *Problems*, and automatically open the error file & line (even in included libraries).
- **Snippets:** `proc`, `func`, `type`, `try` (`std/try.e`), `thread`, `chan`, `eup`, `eup=`, `eup==`, `eupinc`.

---

## Installation & Usage

### VS Code / VSCodium / Antigravity / Cursor

1. Download the `.vsix` for your platform from [GitHub Releases](https://github.com/xfox26/eumt-lsp/releases/latest):
   - **Linux x64 (or VS Code connected to WSL):** `eumt-vscode-linux-x64.vsix`
   - **Windows x64:** `eumt-vscode-win32-x64.vsix`
2. Open **Extensions** (`Ctrl+Shift+X`) → **`...`** menu → **`Install from VSIX...`** → select the downloaded file.
3. Reload the window (`Ctrl+Shift+P` → `Developer: Reload Window`).
4. Ensure **[Euphoria MT v1.0.0](https://github.com/xfox26/EuphoriaMT/releases/latest)** (`eui` / `euc`) is on your `PATH`, or set `eumt.executablePath` / `eumt.compilerPath`.

*Or via CLI:*
```bash
code --install-extension eumt-vscode-linux-x64.vsix
```

### Commands & Keybindings

| Command | Shortcut | Description |
| :--- | :--- | :--- |
| `Euphoria MT: Run Current File (eui)` | `F5` / `Ctrl+Shift+R` | Run file and auto-open error location on `ex.err` |
| `Euphoria MT: Run Current File in Terminal` | — | Run interactive scripts in the Integrated Terminal |
| `Euphoria MT: Syntax Check Current File (eui -test)` | — | Run `eui -batch -test -no-exerr -json` |
| `Euphoria MT: Translate/Compile Current File (euc)` | — | Compile current file with `euc` |
| `Euphoria MT: Open Last ex.err` | — | Open the latest `ex.err` file in the workspace |

### Extension Settings

| Setting | Default | Description |
| :--- | :--- | :--- |
| `eumt.executablePath` | `"eui"` | Path to the `eui` interpreter |
| `eumt.compilerPath` | `"euc"` | Path to the `euc` translator |
| `eumt.lspPath` | `""` | Custom `eumt-lsp` path (empty uses bundled `bin/`) |
| `eumt.euCfgPath` | `""` | Optional explicit `eu.cfg` path |
| `eumt.autoOpenExErr` | `true` | Automatically open error file & line on `ex.err` |
| `eumt.cleanExErrBeforeRun` | `true` | Delete stale `ex.err` before running `eui` |
| `eumt.diagnosticsOnSave` | `true` | Run live diagnostics on save |

### Using `eumt-lsp` in Other Editors (Neovim, Zed, Helix)

Run the standalone binary over `stdio`:
```text
eumt-lsp --stdio [--log <path>] [--cfg <eu.cfg>] [--eui <path-to-eui>] [--version]
```
Keep `lib/libeujson.so` (Linux) or `lib/eujson.dll` (Windows) alongside the executable (`<exe_dir>/lib/`).

---

## Building & Testing from Source

Requires **Euphoria MT `v1.0.0`** (`eui`, `euc`, `eutest`) and **Node.js LTS**.

```bash
# Run LSP server unit tests
eutest -verbose tests/test_*.ex

# Build native LSP binaries (Linux x64 and Windows x64 cross-compile via MinGW)
./scripts/build-lsp.sh --platform linux-x64 --stage-vscode
./scripts/build-lsp.sh --platform windows-x64

# Run full stdio JSON-RPC end-to-end test (compiled binary or interpreter)
node scripts/e2e-test.mjs ./build/linux-x64/eumt-lsp
node scripts/e2e-test.mjs

# Compile, bundle (esbuild), test, validate grammars, and package .vsix
./scripts/build-vsix.sh --target linux-x64
./scripts/build-vsix.sh --target win32-x64
```

---

## Repository Structure

```text
eumt-lsp/
├── eu.cfg                  # LSP server include config (-i src)
├── src/                    # Multi-threaded LSP 3.17 server in Euphoria MT
│   ├── main.ex             # CLI entrypoint & JSON-RPC lifecycle loop
│   ├── json_adapter.e      # Modular wrapper over eu-json Layer 2
│   ├── rpc.e               # Binary stdio framing & stdout/log mutexes
│   ├── uri.e               # Cross-platform file:/// URI normalization
│   ├── config.e            # eu.cfg, EUINC & include resolver
│   ├── eup_virtual.e       # .eup masker built on eu-web's web_tokenize_eup()
│   ├── lexer.e / parser.e  # Resilient Euphoria MT lexer & symbol extractor
│   ├── builtins_db.e       # Built-in types & subprograms catalog
│   ├── workspace_index.e   # Background OS-thread indexer
│   └── providers/          # completion, signature, hover, navigation, diagnostics
├── tests/                  # eutest unit test suites
├── editors/vscode/         # VS Code extension (TypeScript, esbuild, TextMate, snippets)
├── scripts/                # build-lsp.sh, build-vsix.sh, e2e-test.mjs
├── .github/workflows/      # CI (ci.yml) and multi-platform Release (release.yml)
└── project_docs/           # Architecture decisions, roadmap, insights, changelog & upstream log
```

---

## Requirements & Compatibility

- **Runtime:** [Euphoria MT v1.0.0](https://github.com/xfox26/EuphoriaMT/releases/latest) (recommended) or OpenEuphoria 4.2 vanilla.
- **Platforms:** Linux x64 and Windows x64.
- **Bundled dependency:** `eu-json` (`libeujson.so` / `eujson.dll`), loaded from `<exe_dir>/lib/`.

## License

[MIT](LICENSE) © 2027 Douglas Pereira.

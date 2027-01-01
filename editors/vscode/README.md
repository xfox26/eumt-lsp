# Euphoria MT for VS Code

Official language support for **Threaded Euphoria (Euphoria MT)** and **OpenEuphoria 4.2**, powered by the multi-threaded [`eumt-lsp`](https://github.com/xfox26/eumt-lsp) language server.

Works on **VS Code**, **VSCodium**, **Antigravity**, and **Cursor**.

## Features

- **Syntax Highlighting (TextMate)**
  - Euphoria MT / OpenEuphoria 4.2 (`.e`, `.ex`, `.exw`, `.exu`, `.eu`), verified directly against `eui --dump-builtins`.
  - `.eup` web templates (`eu-web`): `<% ... %>`, `<%= ... %>`, `<%== ... %>`, and `<%@ include "..." %>` — including expressions inside HTML attributes (`<a href="<%= url %>">`).
- **Multi-Threaded Language Server (`eumt-lsp`)**
  - Autocomplete (built-ins, keywords, locals, imports, `ns:` namespace filtering, `.eup` HTML guard).
  - Signature help with nested call and `activeParameter` tracking.
  - Hover documentation from `--**` docblocks and origin module.
  - Go to Definition (`F12`) for symbols, `include` paths, and `.eup` `<%@ include %>` directives.
  - Find References and Document Outline (`documentSymbol`).
  - Live syntax diagnostics via `eui -batch -test -no-exerr -json` in a background worker thread.
- **Quick Runner & Automatic `ex.err` Capture**
  - `F5` / `Ctrl+Shift+R`: Run current file with `eui` and automatically open the file/line on runtime or compile errors (including included files and full call stack in *Problems*).
  - Integrated Terminal runner, syntax check (`eui -test`), translator (`euc`), and `Open Last ex.err`.
- **Snippets:** `proc`, `func`, `type`, `try` (`std/try.e`), `thread`, `chan`, `eup`, `eup=`, `eup==`, `eupinc`.

## Requirements

- **Threaded Euphoria** (`eui` / `euc` `v4.2.0-threaded.11+`) or OpenEuphoria 4.2 available on `PATH` (or configured via `eumt.executablePath` / `eumt.compilerPath`).
- The native `eumt-lsp` binary and its `lib/` folder (`libeujson.so` / `eujson.dll`) are bundled automatically in platform-specific `.vsix` releases.

## Settings

| Setting | Default | Description |
| :--- | :--- | :--- |
| `eumt.executablePath` | `"eui"` | Path to the `eui` interpreter |
| `eumt.compilerPath` | `"euc"` | Path to the `euc` translator |
| `eumt.lspPath` | `""` | Custom path to `eumt-lsp` (empty uses bundled binary) |
| `eumt.euCfgPath` | `""` | Optional explicit `eu.cfg` path |
| `eumt.autoOpenExErr` | `true` | Automatically open error file & line when `ex.err` is generated |
| `eumt.cleanExErrBeforeRun` | `true` | Remove stale `ex.err` before running `eui` |
| `eumt.diagnosticsOnSave` | `true` | Run live diagnostics on save |

## License

[MIT](LICENSE) — Douglas Pereira.

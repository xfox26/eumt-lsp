# Changelog

All notable changes to the **Euphoria MT** VS Code extension (`eumt-vscode`) are documented in this file.

## [0.1.1] - 2027-01-02

### Added
- Single universal VSIX bundling both `linux-x64` and `win32-x64` native binaries under `bin/<platform>-<arch>/`.
- GitHub Alert callout formatting (`> [!WARNING]`, `CAUTION`, `IMPORTANT`, `TIP`, `NOTE`) in Hover, Completion, and Signature Help.
- Clickable `[Docs ↗](https://docs.euphoriamt.org/...)` links in Hover for built-ins, standard library modules, and bundle extensions.
- `scripts/sync-builtins-from-docs.py` synchronizing `src/builtins_db.e` (99 entries) directly from Euphoria MT `docs-index.json`.

### Fixed
- `collect_docblock()` now stops cleanly at `--****` section headers, tolerates 1 blank line after `--**` blocks, and preserves fenced code indentation.
- `signatureHelp` trims `**Example`, `**See Also`, and fenced code blocks to keep popups concise.

## [0.1.0] - 2027-01-01

### Added
- TextMate syntax highlighting for **Euphoria MT / OpenEuphoria 4.2** (`.e`, `.ex`, `.exw`, `.exu`, `.eu`), aligned with `eui --dump-builtins` (44 keywords + 2 contextual, 4 primitive types, 95 built-ins).
- Embedded **Euphoria Web Page (`.eup`)** grammar supporting `<% ... %>`, `<%= ... %>`, `<%== ... %>`, and `<%@ include "..." %>`, including HTML attribute embedding via TextMate injection grammar.
- Code snippets (`proc`, `func`, `type`, `try` via `std/try.e`, `thread`, `chan`, `eup`, `eup=`, `eup==`, `eupinc`).
- Runner commands: `Run Current File (eui)` (`F5` / `Ctrl+Shift+R`), `Run Current File in Terminal`, `Syntax Check (eui -test -no-exerr -json)`, `Translate/Compile (euc)`, and `Open Last ex.err`.
- Automatic `ex.err` and JSON Lines (`eui -json`) parser with full multi-level call stack diagnostics and jump-to-error navigation (Windows and Linux paths).
- Multi-threaded `eumt-lsp` language server bundled per platform: completion (local, imports, `ns:`, `.eup` guard), nested `signatureHelp`, `hover` with `--**` docblocks, `definition` (symbols, `include`, `.eup` includes), `references`, `documentSymbol` (*Outline*), and live background diagnostics.

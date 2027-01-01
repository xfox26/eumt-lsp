# Changelog

All notable changes to the **Euphoria MT** VS Code extension (`eumt-vscode`) are documented in this file.

## [0.1.0] - 2027-01-01

### Added
- TextMate syntax highlighting for **Euphoria MT / OpenEuphoria 4.2** (`.e`, `.ex`, `.exw`, `.exu`, `.eu`), aligned with `eui --dump-builtins` (44 keywords + 2 contextual, 4 primitive types, 95 built-ins).
- Embedded **Euphoria Web Page (`.eup`)** grammar supporting `<% ... %>`, `<%= ... %>`, `<%== ... %>`, and `<%@ include "..." %>`, including HTML attribute embedding via TextMate injection grammar.
- Code snippets (`proc`, `func`, `type`, `try` via `std/try.e`, `thread`, `chan`, `eup`, `eup=`, `eup==`, `eupinc`).
- Runner commands: `Run Current File (eui)` (`F5` / `Ctrl+Shift+R`), `Run Current File in Terminal`, `Syntax Check (eui -test -no-exerr -json)`, `Translate/Compile (euc)`, and `Open Last ex.err`.
- Automatic `ex.err` and JSON Lines (`eui -json`) parser with full multi-level call stack diagnostics and jump-to-error navigation (Windows and Linux paths).
- Multi-threaded `eumt-lsp` language server bundled per platform: completion (local, imports, `ns:`, `.eup` guard), nested `signatureHelp`, `hover` with `--**` docblocks, `definition` (symbols, `include`, `.eup` includes), `references`, `documentSymbol` (*Outline*), and live background diagnostics.

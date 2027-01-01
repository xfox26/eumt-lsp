#!/usr/bin/env bash
set -euo pipefail

# Compile, test, validate, and package the VS Code extension (.vsix) from editors/vscode/.
# Option C layout: vsce runs directly inside editors/vscode/.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VSCODE_DIR="${ROOT_DIR}/editors/vscode"

# Ensure MIT LICENSE stays synced for Marketplace / Open VSX packaging
cp "${ROOT_DIR}/LICENSE" "${VSCODE_DIR}/LICENSE"

if [[ -f "${HOME}/.nvm/nvm.sh" ]]; then
  # shellcheck disable=SC1091
  . "${HOME}/.nvm/nvm.sh"
fi

cd "${VSCODE_DIR}"
npm run compile
npm test
npm run validate

mkdir -p "${ROOT_DIR}/build"
VSIX_OUT="${ROOT_DIR}/build/eumt-vscode.vsix"
rm -f "${VSIX_OUT}"

npx --yes @vscode/vsce package --out "${VSIX_OUT}"
ls -lh "${VSIX_OUT}"

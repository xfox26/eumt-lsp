#!/usr/bin/env bash
set -euo pipefail

# Compile, bundle (esbuild), test, validate, and package the VS Code extension (.vsix).
# Supports platform-specific VSIX builds matching VS Code Marketplace / Open VSX targets.
#
# Usage:
#   ./scripts/build-vsix.sh [--target linux-x64|win32-x64] [--out <path>]

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VSCODE_DIR="${ROOT_DIR}/editors/vscode"
TARGET=""
VSIX_OUT=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target)
      TARGET="$2"
      shift 2
      ;;
    --out)
      VSIX_OUT="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

# Ensure MIT LICENSE stays synced for Marketplace / Open VSX packaging
cp "${ROOT_DIR}/LICENSE" "${VSCODE_DIR}/LICENSE"

if [[ -f "${HOME}/.nvm/nvm.sh" ]]; then
  # shellcheck disable=SC1091
  . "${HOME}/.nvm/nvm.sh"
fi

# If a target is specified, stage the matching built LSP binary + lib/ into editors/vscode/bin/
if [[ -n "${TARGET}" ]]; then
  case "${TARGET}" in
    linux-x64)
      LSP_PLAT="linux-x64"
      BIN_NAME="eumt-lsp"
      LIB_NAME="libeujson.so"
      ;;
    win32-x64)
      LSP_PLAT="windows-x64"
      BIN_NAME="eumt-lsp.exe"
      LIB_NAME="eujson.dll"
      ;;
    *)
      echo "Unsupported target: ${TARGET} (expected linux-x64 or win32-x64)" >&2
      exit 1
      ;;
  esac

  SRC_BIN="${ROOT_DIR}/build/${LSP_PLAT}/${BIN_NAME}"
  SRC_LIB="${ROOT_DIR}/build/${LSP_PLAT}/lib/${LIB_NAME}"
  if [[ ! -f "${SRC_BIN}" ]]; then
    echo "ERROR: Built binary not found: ${SRC_BIN}" >&2
    echo "Run ./scripts/build-lsp.sh --platform ${LSP_PLAT} first." >&2
    exit 1
  fi
  rm -rf "${VSCODE_DIR}/bin"
  mkdir -p "${VSCODE_DIR}/bin/lib"
  cp "${SRC_BIN}" "${VSCODE_DIR}/bin/"
  if [[ -f "${SRC_LIB}" ]]; then
    cp "${SRC_LIB}" "${VSCODE_DIR}/bin/lib/"
  fi
fi

cd "${VSCODE_DIR}"
npm run compile
npm run bundle
npm test
npm run validate

mkdir -p "${ROOT_DIR}/build"
if [[ -z "${VSIX_OUT}" ]]; then
  if [[ -n "${TARGET}" ]]; then
    VSIX_OUT="${ROOT_DIR}/build/eumt-vscode-${TARGET}.vsix"
  else
    VSIX_OUT="${ROOT_DIR}/build/eumt-vscode.vsix"
  fi
fi
rm -f "${VSIX_OUT}"

VSCE_ARGS=(package --no-dependencies --out "${VSIX_OUT}")
if [[ -n "${TARGET}" ]]; then
  VSCE_ARGS+=(--target "${TARGET}")
fi

npx --yes @vscode/vsce "${VSCE_ARGS[@]}"
ls -lh "${VSIX_OUT}"

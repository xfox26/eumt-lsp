#!/usr/bin/env bash
set -euo pipefail

# Compile, bundle (esbuild), test, validate, and package the VS Code extension (.vsix).
#
# By default, builds a SINGLE UNIVERSAL VSIX (`build/eumt-vscode.vsix`) bundling both
# `linux-x64` and `win32-x64` native binaries under `bin/<platform>-<arch>/`.
# Pass `--target linux-x64|win32-x64` only if a single-platform VSIX is desired.
#
# Usage:
#   ./scripts/build-vsix.sh [--universal | --target linux-x64|win32-x64] [--out <path>]

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VSCODE_DIR="${ROOT_DIR}/editors/vscode"
TARGET=""
VSIX_OUT=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --universal)
      TARGET=""
      shift
      ;;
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

stage_platform() {
  local lsp_plat="$1"
  local vs_target="$2"
  local bin_name="$3"
  local lib_name="$4"
  local dest_dir="$5"

  local src_bin="${ROOT_DIR}/build/${lsp_plat}/${bin_name}"
  local src_lib="${ROOT_DIR}/build/${lsp_plat}/lib/${lib_name}"
  if [[ ! -f "${src_bin}" ]]; then
    echo "ERROR: Built binary not found: ${src_bin}" >&2
    echo "Run ./scripts/build-lsp.sh --platform ${lsp_plat} first." >&2
    exit 1
  fi
  mkdir -p "${dest_dir}/lib"
  cp "${src_bin}" "${dest_dir}/"
  if [[ -f "${src_lib}" ]]; then
    cp "${src_lib}" "${dest_dir}/lib/"
  fi
  echo "Staged ${vs_target} binary + lib into ${dest_dir}/"
}

rm -rf "${VSCODE_DIR}/bin"
if [[ -n "${TARGET}" ]]; then
  case "${TARGET}" in
    linux-x64)
      stage_platform "linux-x64" "linux-x64" "eumt-lsp" "libeujson.so" "${VSCODE_DIR}/bin"
      ;;
    win32-x64)
      stage_platform "windows-x64" "win32-x64" "eumt-lsp.exe" "eujson.dll" "${VSCODE_DIR}/bin"
      ;;
    *)
      echo "Unsupported target: ${TARGET} (expected linux-x64 or win32-x64)" >&2
      exit 1
      ;;
  esac
else
  # Universal VSIX: include both linux-x64 and win32-x64 binaries
  stage_platform "linux-x64" "linux-x64" "eumt-lsp" "libeujson.so" "${VSCODE_DIR}/bin/linux-x64"
  stage_platform "windows-x64" "win32-x64" "eumt-lsp.exe" "eujson.dll" "${VSCODE_DIR}/bin/win32-x64"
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

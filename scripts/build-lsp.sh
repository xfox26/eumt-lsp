#!/usr/bin/env bash
set -euo pipefail

# Build `eumt-lsp` using Threaded Euphoria's translator (`euc`).
# Respects WSL2 memory limits (-j2) and USE_CCACHE=1.
#
# Also copies `libeujson.so` / `eujson.dll` into `<out_dir>/../lib/` (`build/lib/`
# and `editors/vscode/lib/` when --stage-vscode is used), matching eu-json's
# `loader.e` search path (`<exe_dir>/../lib/`).
#
# Usage:
#   ./scripts/build-lsp.sh [--platform linux-x64|windows-x64] [--stage-vscode]

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PLATFORM="linux-x64"
STAGE_VSCODE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --platform)
      PLATFORM="$2"
      shift 2
      ;;
    --stage-vscode)
      STAGE_VSCODE=1
      shift
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

export USE_CCACHE="${USE_CCACHE:-1}"
OUT_DIR="${ROOT_DIR}/build/${PLATFORM}"
OUT_LIB_DIR="${ROOT_DIR}/build/lib"
WORK_DIR="${ROOT_DIR}/build/work-${PLATFORM}"
rm -rf "${WORK_DIR}"
mkdir -p "${OUT_DIR}" "${OUT_LIB_DIR}" "${WORK_DIR}"

echo "Building eumt-lsp for ${PLATFORM} (USE_CCACHE=${USE_CCACHE}, -j2)..."

case "${PLATFORM}" in
  linux-x64)
    OUT_BIN="${OUT_DIR}/eumt-lsp"
    EUJSON_LIB="${EUJSON_LIB:-/home/doug/.local/opt/threaded-euphoria-4.2.0-linux-x64/lib/libeujson.so}"
    if [[ ! -f "${EUJSON_LIB}" ]]; then
      EUJSON_LIB="/home/doug/eu-json/lib/libeujson.so"
    fi
    (
      cd "${WORK_DIR}"
      euc -con -c "${ROOT_DIR}/eu.cfg" -build-dir "${WORK_DIR}/c_build" -o "${OUT_BIN}" "${ROOT_DIR}/src/main.ex"
    )
    ;;
  windows-x64)
    OUT_BIN="${OUT_DIR}/eumt-lsp.exe"
    THREADEU_WIN_LIB="${THREADEU_WIN_LIB:-/home/doug/threadEU/source/build-windows-x64/eu.a}"
    EUJSON_LIB="${EUJSON_LIB:-/home/doug/eu-json/build/dist-windows-x64/eujson.dll}"
    if [[ ! -f "${EUJSON_LIB}" ]]; then
      EUJSON_LIB="/home/doug/eu-json/lib/eujson.dll"
    fi
    if [[ ! -f "${THREADEU_WIN_LIB}" ]]; then
      echo "ERROR: Windows runtime library not found: ${THREADEU_WIN_LIB}" >&2
      echo "Set THREADEU_WIN_LIB to the path of windows-x64 eu.a." >&2
      exit 1
    fi
    # Omit -con and -arch when bin/eu.cfg already specifies them (euc rejects duplicates).
    (
      cd "${WORK_DIR}"
      euc -plat WINDOWS -cc-prefix x86_64-w64-mingw32- \
        -lib "${THREADEU_WIN_LIB}" \
        -c "${ROOT_DIR}/eu.cfg" -build-dir "${WORK_DIR}/c_build" \
        -o "${OUT_BIN}" "${ROOT_DIR}/src/main.ex"
    )
    ;;
  *)
    echo "Unsupported platform: ${PLATFORM}" >&2
    exit 1
    ;;
esac

rm -rf "${WORK_DIR}"
ls -lh "${OUT_BIN}"

if [[ -f "${EUJSON_LIB}" ]]; then
  cp "${EUJSON_LIB}" "${OUT_LIB_DIR}/"
  echo "Copied $(basename "${EUJSON_LIB}") to build/lib/"
else
  echo "WARNING: eu-json shared library not found: ${EUJSON_LIB}" >&2
fi

if [[ "${STAGE_VSCODE}" -eq 1 ]]; then
  mkdir -p "${ROOT_DIR}/editors/vscode/bin" "${ROOT_DIR}/editors/vscode/lib"
  cp "${OUT_BIN}" "${ROOT_DIR}/editors/vscode/bin/"
  if [[ -f "${EUJSON_LIB}" ]]; then
    cp "${EUJSON_LIB}" "${ROOT_DIR}/editors/vscode/lib/"
  fi
  echo "Staged binary + lib to editors/vscode/{bin,lib}/"
fi

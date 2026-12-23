#!/usr/bin/env bash
# GhostOS unified build entrypoint
# Usage: ./tools/build.sh <x86|x86_64|arm|arm64> [--iso] [-j<jobs>]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AOSP="${GHOSTOS_AOSP_DIR:-${ROOT}/aosp}"
ARCH="${1:-}"
shift || true

MAKE_ISO=0
JOBS="$(nproc)"
for arg in "$@"; do
    case "$arg" in
        --iso) MAKE_ISO=1 ;;
        -j*)   JOBS="${arg#-j}" ;;
        *)     echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
done

if [[ -z "$ARCH" ]]; then
    echo "Usage: $0 <x86|x86_64|arm|arm64> [--iso] [-j<jobs>]" >&2
    exit 1
fi

case "$ARCH" in
    x86)    DEVICE=generic_x86 ;;
    x86_64) DEVICE=generic_x86_64 ;;
    arm)    DEVICE=generic ;;
    arm64)  DEVICE=generic_arm64 ;;
    *)      echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac

if [[ ! -d "$AOSP/build/make" ]]; then
    echo "[GhostOS] AOSP source not found at $AOSP; run ./tools/setup.sh first." >&2
    exit 1
fi

cd "$AOSP"
# shellcheck disable=SC1091
source build/envsetup.sh
lunch "ghostos_${ARCH}-trunk_staging-eng"
m -j"${JOBS}"

echo "[GhostOS] Build output: ${AOSP}/out/target/product/${DEVICE}"
if [[ "$MAKE_ISO" == "1" ]]; then
    "${ROOT}/tools/build_iso.sh" "$ARCH"
fi

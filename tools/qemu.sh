#!/usr/bin/env bash
# Boot a GhostOS ISO in QEMU (x86_64, BIOS + serial console)
set -euo pipefail
ISO="${1:?Usage: $0 <ghostos.iso>}"
command -v qemu-system-x86_64 >/dev/null || {
    echo "[GhostOS] Install qemu-system-x86 first: sudo apt-get install qemu-system-x86" >&2
    exit 1
}
exec qemu-system-x86_64 \
    -m 2048 -smp 2 -enable-kvm \
    -cdrom "${ISO}" \
    -boot d \
    -nographic

#!/usr/bin/env bash
# GhostOS build environment bootstrap (Ubuntu 22.04 / 24.04 LTS)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_URL="https://storage.googleapis.com/git-repo-downloads/repo"

echo "[GhostOS] Installing build dependencies..."
sudo apt-get update -qq
sudo apt-get install -y --no-install-recommends \
    git-core gnupg flex bison build-essential zip curl zlib1g-dev \
    libc6-dev-i386 libncurses5 libssl-dev libxml2-utils xsltproc \
    unzip fontconfig python3 openjdk-21-jdk \
    xorriso grub-pc-bin grub-efi-amd64-bin mtools squashfs-tools \
    e2fsprogs cpio wget file

echo "[GhostOS] Installing repo launcher..."
mkdir -p "${HOME}/bin"
curl -fsSL "${REPO_URL}" -o "${HOME}/bin/repo"
chmod a+x "${HOME}/bin/repo"
export PATH="${HOME}/bin:${PATH}"

echo "[GhostOS] Initializing source tree in ${ROOT}/aosp ..."
mkdir -p "${ROOT}/aosp"
cd "${ROOT}/aosp"
git config --global user.name  "${GIT_USER_NAME:-GhostOS Builder}"
git config --global user.email "${GIT_USER_EMAIL:-builder@ghostos.local}"
repo init -u https://github.com/Defaultuesr/GhostOS -m manifest/ghostos.xml --depth=1
repo sync -c -j"${SYNC_JOBS:-4}" --no-tags --fail-fast

echo "[GhostOS] Ready. Next: ./tools/build.sh x86_64"

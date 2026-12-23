# GhostOS 构建指南

## 1. 硬件与软件要求

| 项目 | 最低 | 推荐 |
| --- | --- | --- |
| CPU | 8 核（支持 64 位） | 16–32 核 |
| 内存 | 16 GB | 64 GB 及以上 |
| 磁盘 | 250 GB（单架构） | 400 GB 以上 SSD（四架构） |
| 系统 | Ubuntu 22.04 / 24.04 LTS | Ubuntu 24.04 LTS |
| 网络 | 稳定，可访问 android.googlesource.com 与 github.com | 100 Mbps+ |
| JDK | AOSP 自带 `prebuilts/jdk/jdk21` | 系统另装 OpenJDK 21 |

AOSP `android-17.0.0_r2` 的 `default.xml` 包含 **1089 个 git 项目**；`repo sync --depth=1` 后源码约 120–180 GB，单架构编译产物约 40–80 GB。本次 GhostOS 发布环境的配置为 5 核 / 8 GB RAM / 119 GB 磁盘，不足以完成 AOSP 17 全量编译，因此仅发布源码工程与 Bootstrap ISO。

## 2. 同步源码

```bash
sudo apt-get update
sudo apt-get install -y git-core gnupg flex bison build-essential zip curl \
    zlib1g-dev libc6-dev-i386 libncurses5 libssl-dev libxml2-utils xsltproc \
    unzip fontconfig python3 openjdk-21-jdk xorriso grub-pc-bin \
    grub-efi-amd64-bin mtools squashfs-tools e2fsprogs cpio

mkdir -p ~/bin ~/ghostos
curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o ~/bin/repo
chmod +x ~/bin/repo
export PATH=~/bin:$PATH

cd ~/ghostos
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
repo init -u https://github.com/Defaultuesr/GhostOS -m manifest/ghostos.xml --depth=1
repo sync -c -j4 --no-tags
```

`manifest/ghostos.xml` 由 AOSP 官方 `default.xml` 生成，保留 `<default revision="refs/tags/android-17.0.0_r2">`，并追加：

```xml
<remote name="ghostos" fetch="https://github.com/Defaultuesr" />
<project path="vendor/ghostos" name="GhostOS" remote="ghostos" revision="refs/heads/main" />
```

## 3. 编译各架构

```bash
cd ~/ghostos
source build/envsetup.sh

# x86 (32-bit)
lunch ghostos_x86-trunk_staging-eng
m -j$(nproc)

# x86_64 (64-bit)
lunch ghostos_x86_64-trunk_staging-eng
m -j$(nproc)

# ARMv7 (32-bit ARM)
lunch ghostos_arm-trunk_staging-eng
m -j$(nproc)

# ARM64
lunch ghostos_arm64-trunk_staging-eng
m -j$(nproc)
```

亦可一键调用：`./tools/build.sh x86_64 -j16`，或 `./tools/build.sh x86_64 --iso -j16`。

切换架构前建议 `m clean` 或使用独立 `OUT_DIR`：

```bash
export OUT_DIR=out/x86_64
```

产物位于 `out/target/product/<device>/`：`kernel`、`ramdisk.img`、`system.img`、`vendor.img`、`product.img`、`system_ext.img`、`super.img` 等。

## 4. 常见问题

- **内存不足 / ninja 被 OOM kill**：降低 `-j` 并发数，并增大 swap（建议 ≥ 16 GB）。
- **`repo sync` 超时**：使用 `-j4 --fail-fast`，重复执行可断点续传。
- **32 位 ARM / x86 目标与 64 位目标共用 OUT_DIR 冲突**：为每个架构设置不同 `OUT_DIR`。
- **ISO 超过 GitHub Release 2 GB 限制**：使用 `split -b 1900M` 分卷上传，并在发布说明中给出合并命令。

## 5. GitHub Actions

`.github/workflows/build.yml` 定义了两条流水线：

1. `bootstrap-iso`：在 `ubuntu-latest` 上生成并上传 Bootstrap / Installer ISO（约 30–60 MB，可直接下载）。
2. `aosp-build`：使用 `self-hosted` runner（要求 ≥ 64 GB RAM、≥ 400 GB 磁盘）按矩阵编译四种架构并打包 ISO，产出 Release 附件。

如需在自己账号启用全量构建，请在仓库 Settings → Actions → Runners 中添加符合条件的自托管 runner。

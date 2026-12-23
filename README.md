# GhostOS

基于 **AOSP android-17.0.0_r2（Android 17）** 的开源操作系统工程，面向 x86（32 位）、x86_64（64 位）、ARMv7（32 位 arm）与 ARM64 四种架构，提供完整的源码清单、产品配置、品牌资源、ISO 打包工具链与可引导的 GhostOS Bootstrap / Installer ISO。

> **重要说明**：本仓库提供 GhostOS 的**完整源码工程与构建/打包流水线**，以及一个**真实可引导的 x86_64 Bootstrap / Installer ISO**。受构建机资源限制（本次构建环境为 5 核 / 8 GB RAM / 119 GB 磁盘），AOSP 17 全量系统（1089 个 git 仓库，官方建议 ≥ 64 GB RAM、≥ 400 GB 磁盘、数小时/架构）并未在此环境内完成编译，因此 **Release 中不包含已编译的 AOSP 四架构 system.img / 完整系统 ISO**。按照 [docs/BUILD.md](docs/BUILD.md) 在合规构建机上执行即可产出完整 GhostOS 系统镜像与 ISO。

## 架构支持

| 目标 | 架构 | 基础 AOSP 产品 | lunch 目标 | 输出设备 |
| --- | --- | --- | --- | --- |
| `ghostos_x86` | x86 (i686, 32 位) | `aosp_x86` | `ghostos_x86-trunk_staging-eng` | `generic_x86` |
| `ghostos_x86_64` | x86_64 (amd64, 64 位) | `aosp_x86_64` | `ghostos_x86_64-trunk_staging-eng` | `generic_x86_64` |
| `ghostos_arm` | armv7-a-neon (32 位 ARM) | `aosp_arm` | `ghostos_arm-trunk_staging-eng` | `generic` |
| `ghostos_arm64` | arm64-v8a (64 位 ARM) | `aosp_arm64` | `ghostos_arm64-trunk_staging-eng` | `generic_arm64` |

AOSP `android-17.0.0_r2` 的 `build/target/product/AndroidProducts.mk` 中仍保留 `aosp_arm`、`aosp_x86`、`aosp_x86_64`、`aosp_arm64` 四个通用目标，因此 32 位 x86 与 32 位 ARM 均可构建。

## 快速开始

### 1. 同步源码

```bash
mkdir ~/ghostos && cd ~/ghostos
curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o ~/bin/repo
chmod +x ~/bin/repo
export PATH=~/bin:$PATH
repo init -u https://github.com/Defaultuesr/GhostOS -m manifest/ghostos.xml --depth=1
repo sync -c -j4 --no-tags
```

### 2. 编译系统

```bash
cd ~/ghostos
source build/envsetup.sh
lunch ghostos_x86_64-trunk_staging-eng
m -j$(nproc)
```

或使用统一脚本：

```bash
./tools/build.sh x86_64 --iso -j16
```

### 3. 生成可引导 ISO（x86 / x86_64）

```bash
./tools/build_iso.sh x86_64
# 输出: out/GhostOS-x86_64-1.0.0.iso (BIOS + UEFI 混合引导)
```

### 4. 仅体验可引导 ISO（无需编译 AOSP）

下载 [Releases](https://github.com/Defaultuesr/GhostOS/releases) 中的 `GhostOS-1.0.0-x86_64-bootstrap.iso`，用 QEMU 或 Rufus / Ventoy 写入 U 盘启动：

```bash
./tools/qemu.sh out/GhostOS-1.0.0-x86_64-bootstrap.iso
```

该 ISO 为基于 Linux 6.12 LTS + BusyBox 的 **GhostOS 引导/安装/救援环境**，用于启动 x86_64 硬件、检查磁盘并把 GhostOS AOSP 系统镜像写入目标设备；它**不是**已编译的 Android 系统本体。

## 目录结构

```text
GhostOS/
├── manifest/ghostos.xml          # repo 清单：AOSP android-17.0.0_r2 + GhostOS 项目
├── ghostos/                      # AOSP vendor/ghostos 产品与品牌工程
│   ├── AndroidProducts.mk        # 4 个架构产品定义
│   ├── ghostos_*.mk              # 各架构产品配置
│   ├── ghostos_common.mk         # 公共属性、包名与 SELinux 目录
│   ├── Android.bp / init/        # init.ghostos.rc
│   ├── overlay/                  # framework-res 品牌字符串覆盖
│   ├── branding/                 # bootanimation.zip
│   └── sepolicy/                 # GhostOS SELinux 属性类型
├── tools/
│   ├── setup.sh                  # 依赖安装 + repo sync
│   ├── build.sh                  # 四架构统一编译入口
│   ├── build_iso.sh              # AOSP 产物 -> 可引导混合 ISO
│   ├── build_bootstrap_iso.sh    # Bootstrap / Installer ISO 构建
│   └── qemu.sh                   # QEMU 启动验证
├── bootstrap/                    # Bootstrap ISO 说明
├── docs/                         # 构建、架构、ISO 文档
└── .github/workflows/build.yml   # 自动化构建流程（支持自托管 runner）
```

## 构建要求

- **完整 AOSP 编译**：Ubuntu 22.04/24.04，JDK 21（AOSP 自带 prebuilts/jdk/jdk21），建议 ≥ 16 核 CPU、**≥ 64 GB RAM**、**≥ 400 GB 可用磁盘**（单次 `repo sync` 即包含 1089 个仓库）。
- **Bootstrap ISO 打包**：仅需 2 GB 磁盘与网络，Ubuntu 22.04/24.04 上执行 `./tools/build_bootstrap_iso.sh`。
- **GitHub Release 限制**：单个 Release 附件上限 2 GB；若完整 AOSP ISO 超过 2 GB，请使用分卷压缩或外部分发。

## 许可

GhostOS 自有脚本与配置采用 [Apache License 2.0](LICENSE)；AOSP 源码遵循各上游项目许可（主要为 Apache 2.0 / GPL / BSD）；Bootstrap ISO 内含 Alpine Linux 的 Linux 内核（GPL-2.0）与 BusyBox（GPL-2.0），为合规起见内核与 BusyBox 源码获取方式见 [docs/ISO.md](docs/ISO.md)。

---

## English summary

GhostOS is an AOSP `android-17.0.0_r2`-based open-source OS project targeting **x86, x86_64, ARMv7 and ARM64**. This repository contains the complete `repo` manifest, product configurations for all four architectures, branding resources, ISO packaging toolchain, CI workflow, and a **real bootable x86_64 Bootstrap/Installer ISO** published in Releases. Full AOSP system images were not compiled in the constrained build sandbox; use the provided scripts on a ≥64 GB RAM / ≥400 GB disk machine to produce them.

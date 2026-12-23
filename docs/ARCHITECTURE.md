# GhostOS 架构与启动流程

## 源码分层

```text
AOSP android-17.0.0_r2 (1089 projects)
  ├── build/target/product/aosp_<arch>.mk   # 上游通用产品基线
  ├── build/target/board/generic*/BoardConfig.mk  # 上游通用板级配置
  └── vendor/ghostos/                        # GhostOS 定制层
       ├── AndroidProducts.mk                # 4 个 ghostos_* 产品
       ├── ghostos_common.mk                 # 品牌属性、overlay、sepolicy、动画
       ├── init/ + Android.bp                # init.ghostos.rc -> vendor/etc/init/
       ├── overlay/                          # framework-res 字符串覆盖
       ├── branding/                         # bootanimation.zip
       └── sepolicy/                         # ro.ghostos.* 属性上下文
```

GhostOS 采用**继承而非修改上游**的策略：四个产品分别 `inherit-product` 对应的 `aosp_*` 产品，复用其动态分区、GSI 与通用板级定义，再叠加 GhostOS 品牌与初始化配置。这样每次升级 AOSP 标签时只需调整 `manifest/ghostos.xml` 的 `revision`。

## x86 / x86_64 启动链（ISO）

```text
BIOS (El Torito) / UEFI (BOOTX64.EFI)
        │
        ▼
GRUB 2.12  →  /boot/ghostos/vmlinuz + /boot/ghostos/initrd.img
        │        cmdline: root=/dev/ram0 rdinit=/iso-init
        ▼
/iso-init（附加 cpio 层）
        │  挂载 ISO9660，loop 挂载 system/vendor/product/system_ext.squashfs
        ▼
/system/bin/init（Android init）→ zygote → system_server → Launcher
```

要使 AOSP 内核能从 ISO 直接启动，需在内核配置中启用：

```text
CONFIG_ISO9660_FS=y
CONFIG_SQUASHFS_FS=y
CONFIG_SQUASHFS_FS_SQBLOCK_ALLOCATOR=y
CONFIG_BLK_DEV_LOOP=y
CONFIG_SCSI=y / CONFIG_BLK_DEV_SD=y / CONFIG_SR_MOD=y
CONFIG_USB_STORAGE=y / CONFIG_USB_XHCI_HCD=y
```

AOSP `generic_x86` / `generic_x86_64` 的默认内核配置未打开上述全部选项，因此需使用启用这些选项的内核（例如基于 `android14-6.1` 或 `common/android16-6.12` 自定义内核）配合 `tools/build_iso.sh`。

## ARM / ARM64 启动链

ARM 目标面向开发板与虚拟机，不生成 PC BIOS ISO：

- **ARM64**：通过 UEFI + DTB（如 QEMU `-machine virt`、Rockchip / Amlogic 板卡）或 U-Boot 加载 `kernel` + `ramdisk.img`，`system.img` 写入 eMMC/SD/NVMe。
- **ARMv7**：通过 U-Boot 加载 `zImage` + `ramdisk.img` + DTB，使用 `fastboot` 或 `dd` 烧录分区镜像。

## Bootstrap / Installer ISO

独立于 AOSP 编译产物的可引导救援环境，用于：

- 在 x86_64 物理机 / 虚拟机上验证引导链；
- 用 `blkid`、`fdisk` 检查磁盘；
- 通过 `ghostos-install` 将 AOSP `system.img` / `super.img` 写入目标设备。

内核为 Alpine Linux 6.12 LTS（GPL-2.0），用户态为 BusyBox 1.37（GPL-2.0），仅打包引导所需的内核模块（isofs / loop / squashfs / ext4 / USB 存储 / AHCI / VirtIO 等）。

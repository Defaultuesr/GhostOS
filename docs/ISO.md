# GhostOS ISO 说明

## 两种 ISO

| 文件 | 内容 | 用途 | 是否包含 AOSP 系统 |
| --- | --- | --- | --- |
| `GhostOS-1.0.0-x86_64-bootstrap.iso` | Linux 6.12 LTS + BusyBox + GRUB + `ghostos-install` | 引导、磁盘检查、安装 AOSP 镜像、救援 | 否（引导/安装环境） |
| `GhostOS-x86_64-1.0.0.iso`（由 `tools/build_iso.sh` 生成） | GRUB + AOSP kernel + ramdisk + squashfs 化的 system/vendor/product/system_ext | 直接启动完整 GhostOS | 是，需先完成 AOSP 编译 |

两者均为 **isohybrid（BIOS + UEFI 双引导）** ISO，可用 `dd`、Rufus、Ventoy 写入 U 盘，或直接在 QEMU / VMware / VirtualBox 中启动。

## 构建 Bootstrap ISO

```bash
./tools/build_bootstrap_iso.sh out/GhostOS-1.0.0-x86_64-bootstrap.iso
```

脚本从 Alpine Linux 官方源下载 `linux-lts-6.12.120-r0.apk` 与 `busybox-static-1.37.0-r15.apk`，抽取内核与 BusyBox，计算引导所需内核模块闭包，生成 initramfs 与 GRUB 混合引导 ISO。可通过环境变量 `ALPINE_MIRROR`、`GHOSTOS_CACHE_DIR` 自定义镜像与缓存目录。

第三方组件源码与许可：

- Linux 内核 6.12.120（GPL-2.0）：https://git.alpinelinux.org/aports/tree/main/linux-lts
- BusyBox 1.37.0（GPL-2.0）：https://git.alpinelinux.org/aports/tree/main/busybox

## 构建完整 AOSP ISO

完成 `./tools/build.sh x86_64` 后执行：

```bash
./tools/build_iso.sh x86_64
```

脚本会：

1. 将稀疏 ext4 镜像经 `simg2img` 转换，用 `debugfs rdump` 提取根文件系统；
2. 用 `mksquashfs -comp xz` 生成 `system.squashfs` / `vendor.squashfs` / `product.squashfs` / `system_ext.squashfs`；
3. 将 `/iso-init` 作为附加 cpio 层拼接到 AOSP `ramdisk.img` 之后（Linux initramfs 支持多段压缩 cpio 拼接）；
4. 用 `grub-mkimage` 生成 BIOS El Torito 与 UEFI `BOOTX64.EFI` 引导镜像；
5. 用 `xorriso` 生成卷标为 `GHOSTOSISO` 的混合 ISO。

## 验证

```bash
./tools/qemu.sh out/GhostOS-1.0.0-x86_64-bootstrap.iso
# 或检查 ISO 引导结构
xorriso -indev out/GhostOS-1.0.0-x86_64-bootstrap.iso -report_el_torito plain
file out/GhostOS-1.0.0-x86_64-bootstrap.iso
```

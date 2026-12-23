# GhostOS Bootstrap / Installer ISO

该目录说明通过 `tools/build_bootstrap_iso.sh` 生成的 `GhostOS-1.0.0-x86_64-bootstrap.iso`。

- 内核：Linux 6.12.120 LTS（Alpine Linux，GPL-2.0）
- 用户态：BusyBox 1.37.0 static（GPL-2.0）
- 引导：GRUB 2.12，isohybrid（BIOS El Torito + UEFI BOOTX64.EFI）
- 卷标：`GHOSTOSBOOT`
- 启动后可用命令：`ghostos-install`、`blkid`、`fdisk`、`mount`、`dd`

它不是 AOSP 系统本体，而是用于安装、救援与验证 GhostOS AOSP 镜像的可引导环境。

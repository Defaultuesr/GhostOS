#!/usr/bin/env bash
# Turn AOSP build outputs into a bootable hybrid (BIOS + UEFI) GhostOS ISO.
# Usage: ./tools/build_iso.sh <x86|x86_64|arm|arm64>
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AOSP="${GHOSTOS_AOSP_DIR:-${ROOT}/aosp}"
ARCH="${1:-x86_64}"

case "$ARCH" in
    x86)    DEVICE=generic_x86 ;;
    x86_64) DEVICE=generic_x86_64 ;;
    arm)    DEVICE=generic ;;
    arm64)  echo "[GhostOS] ARM targets boot via U-Boot / UEFI+DTB, not a PC ISO." >&2
            echo "[GhostOS] Use fastboot or dd the generated *.img files to an ARM device." >&2
            exit 1 ;;
    *)      echo "Usage: $0 <x86|x86_64>" >&2; exit 1 ;;
esac

OUT="${AOSP}/out/target/product/${DEVICE}"
ISO_WORK="${ROOT}/out/iso-${ARCH}"
ISO_FILE="${ROOT}/out/GhostOS-${ARCH}-1.0.0.iso"

for tool in xorriso grub-mkimage mksquashfs simg2img debugfs cpio gzip; do
    command -v "$tool" >/dev/null || { echo "[GhostOS] Missing tool: $tool" >&2; exit 1; }
done
[[ -f "${OUT}/kernel" ]] || { echo "[GhostOS] Missing ${OUT}/kernel; build first." >&2; exit 1; }
[[ -f "${OUT}/ramdisk.img" ]] || { echo "[GhostOS] Missing ${OUT}/ramdisk.img" >&2; exit 1; }
[[ -f "${OUT}/system.img" ]] || { echo "[GhostOS] Missing ${OUT}/system.img" >&2; exit 1; }

rm -rf "${ISO_WORK}"
mkdir -p "${ISO_WORK}/boot/grub/i386-pc" "${ISO_WORK}/boot/ghostos" "${ISO_WORK}/initrd-stage"
cd "${ISO_WORK}"

cp "${OUT}/kernel" boot/ghostos/vmlinuz

# Convert sparse ext4 partition images into squashfs (read-only, GRUB/loop friendly)
convert_partition() {
    local img="$1" name="$2"
    [[ -f "$img" ]] || return 0
    local raw="initrd-stage/${name}.raw" rootfs="initrd-stage/${name}.rootfs"
    if file "$img" | grep -q "Android sparse image"; then
        simg2img "$img" "$raw"
    else
        cp "$img" "$raw"
    fi
    mkdir -p "$rootfs"
    debugfs -R "rdump / ${rootfs}" "$raw" >/dev/null 2>&1 || \
        { echo "[GhostOS] Failed to extract $img" >&2; return 1; }
    mksquashfs "$rootfs" "boot/ghostos/${name}.squashfs" -comp xz -b 1M -noappend -quiet
    rm -rf "$raw" "$rootfs"
}

convert_partition "${OUT}/system.img"     system
convert_partition "${OUT}/vendor.img"     vendor
convert_partition "${OUT}/product.img"    product
convert_partition "${OUT}/system_ext.img" system_ext

# /iso-init: locate the ISO, loop-mount GhostOS partitions, and hand off to Android init
mkdir -p initrd-stage/iso-init.d
cat > initrd-stage/iso-init.d/iso-init <<'EOF'
#!/bin/sh
mount -t proc proc /proc 2>/dev/null
mount -t sysfs sysfs /sys 2>/dev/null
mount -t devtmpfs devtmpfs /dev 2>/dev/null
mkdir -p /mnt/ghostos-iso /system /vendor /product /system_ext
for dev in /dev/sr0 /dev/sr1 /dev/sda1 /dev/sdb1 /dev/nvme0n1p1; do
    [ -b "$dev" ] || continue
    mount -o ro "$dev" /mnt/ghostos-iso 2>/dev/null || continue
    [ -f /mnt/ghostos-iso/boot/ghostos/system.squashfs ] || { umount /mnt/ghostos-iso; continue; }
    for part in system vendor product system_ext; do
        img="/mnt/ghostos-iso/boot/ghostos/${part}.squashfs"
        [ -f "$img" ] && mount -t squashfs -o ro,loop "$img" "/${part}" 2>/dev/null
    done
    break
done
exec /system/bin/init
EOF
chmod +x initrd-stage/iso-init.d/iso-init
(cd initrd-stage/iso-init.d && find . -depth -print0 | cpio --null -ov --format=newc 2>/dev/null | gzip -9 > "${ISO_WORK}/boot/ghostos/iso-init.cpio.gz")
cat "${OUT}/ramdisk.img" boot/ghostos/iso-init.cpio.gz > boot/ghostos/initrd.img

cat > boot/grub/grub.cfg <<'EOF'
serial --unit=0 --speed=115200 --word=8 --parity=no --stop=1
terminal_input serial console
terminal_output serial console
set default=0
set timeout=5
set menu_color_normal=white/black
set menu_color_highlight=black/magenta

menuentry "GhostOS 1.0 (Live / Installer)" {
    search --no-floppy --label --set=root GHOSTOSISO
    linux /boot/ghostos/vmlinuz root=/dev/ram0 rdinit=/iso-init \
        androidboot.hardware=ghostos androidboot.selinux=permissive quiet
    initrd /boot/ghostos/initrd.img
}
menuentry "GhostOS (boot installed system on /dev/sda1)" {
    search --no-floppy --label --set=root GHOSTOSISO
    linux /boot/ghostos/vmlinuz root=/dev/sda1 rw \
        androidboot.hardware=ghostos androidboot.selinux=permissive quiet
    initrd /boot/ghostos/initrd.img
}
EOF

# BIOS (El Torito) and UEFI (BOOTX64.EFI) GRUB images
grub-mkimage -O i386-pc-eltorito -p /boot/grub -o boot/grub/i386-pc/eltorito.img \
    -d /usr/lib/grub/i386-pc biosdisk iso9660 normal boot linux configfile search search_label serial
grub-mkimage -O x86_64-efi -p /boot/grub -o boot/grub/efiboot.img \
    -d /usr/lib/grub/x86_64-efi fat iso9660 part_gpt part_msdos normal boot linux configfile search search_label

mkdir -p EFI/BOOT
cp boot/grub/efiboot.img EFI/BOOT/BOOTX64.EFI

ISOHYBRID_MBR="/usr/lib/grub/i386-pc/boot_hybrid.img"
[[ -f "$ISOHYBRID_MBR" ]] || ISOHYBRID_MBR="/usr/lib/ISOLINUX/isohdpfx.bin"

xorriso -as mkisofs \
    -iso-level 3 -R -J -V GHOSTOSISO -A "GhostOS 1.0 ${ARCH}" -publisher "GhostOS Project" \
    -b boot/grub/i386-pc/eltorito.img -no-emul-boot -boot-load-size 4 -boot-info-table \
    -eltorito-alt-boot -e boot/grub/efiboot.img -no-emul-boot \
    -isohybrid-mbr "$ISOHYBRID_MBR" \
    -isohybrid-gpt-basdat \
    -o "${ISO_FILE}" .

echo "[GhostOS] ISO created: ${ISO_FILE}"

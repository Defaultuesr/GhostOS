#!/usr/bin/env bash
# Build the GhostOS 1.0 Bootstrap / Installer hybrid ISO (x86_64, BIOS + UEFI).
#
# This ISO is a real, bootable rescue/installer environment built from the
# Linux 6.12 LTS kernel (Alpine Linux) + BusyBox. It is NOT a full AOSP system
# image: it is used to boot x86/x86_64 hardware, inspect disks, and install a
# GhostOS AOSP system image produced by ./tools/build.sh.
#
# Usage: ./tools/build_bootstrap_iso.sh [output.iso]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d /tmp/ghostos-bootstrap.XXXXXX)"
CACHE="${GHOSTOS_CACHE_DIR:-${WORK}/cache}"
OUT="${1:-${ROOT}/out/GhostOS-1.0.0-x86_64-bootstrap.iso}"

ALPINE_MIRROR="${ALPINE_MIRROR:-https://dl-cdn.alpinelinux.org/alpine/v3.21/main/x86_64}"
KERNEL_APK="${KERNEL_APK:-linux-lts-6.12.120-r0.apk}"
BUSYBOX_APK="${BUSYBOX_APK:-busybox-static-1.37.0-r15.apk}"
KVER="6.12.120-0-lts"

for tool in tar gzip cpio xorriso grub-mkimage depmod; do
    command -v "$tool" >/dev/null || { echo "[GhostOS] Missing tool: $tool" >&2; exit 1; }
done
mkdir -p "${CACHE}" "$(dirname "${OUT}")" "${WORK}/iso/boot/grub" "${WORK}/rootfs"

fetch() {
    local f="$1"
    if [[ ! -f "${CACHE}/${f}" ]]; then
        echo "[GhostOS] Fetching ${f} ..."
        curl -fsSL "${ALPINE_MIRROR}/${f}" -o "${CACHE}/${f}"
    fi
}
fetch "${KERNEL_APK}"
fetch "${BUSYBOX_APK}"

echo "[GhostOS] Extracting kernel, modules and BusyBox..."
tar -xzf "${CACHE}/${KERNEL_APK}" -C "${WORK}" --wildcards 'boot/vmlinuz-lts' 'lib/modules/*' 2>/dev/null
tar -xzf "${CACHE}/${BUSYBOX_APK}" -C "${WORK}/rootfs" --wildcards 'bin/busybox.static' 2>/dev/null
mkdir -p "${WORK}/iso/boot"
cp "${WORK}/boot/vmlinuz-lts" "${WORK}/iso/boot/ghostos-vmlinuz"

# Move modules into initramfs root, decompress and generate dependency index
mkdir -p "${WORK}/rootfs/lib"
cp -a "${WORK}/lib/modules" "${WORK}/rootfs/lib/"
find "${WORK}/rootfs/lib/modules/${KVER}/kernel" -name "*.ko.gz" -exec sh -c \
    'for f; do gzip -dc "$f" > "${f%.gz}"; rm -f "$f"; done' _ {} +
depmod -b "${WORK}/rootfs" "${KVER}"

# Keep only modules reachable from the boot-critical set
MODULES="isofs loop squashfs ext4 usb-storage sd_mod sr_mod cdrom virtio_blk ahci ata_piix xhci_hcd ehci_hcd uhci_hcd"
python3 - "${WORK}/rootfs" "${KVER}" ${MODULES} <<'PY'
import os, sys, glob
rootfs, kver, wanted = sys.argv[1], sys.argv[2], sys.argv[3:]
moddir = os.path.join(rootfs, "lib/modules", kver)
dep = os.path.join(moddir, "modules.dep")
lines = open(dep).read().splitlines()
graph, bymod = {}, {}
for line in lines:
    if ":" not in line: continue
    mod, deps = line.strip().split(":", 1)
    graph[os.path.basename(mod)] = [os.path.basename(d) for d in deps.split()]
    bymod[os.path.basename(mod)] = line
wanted = [m if m.endswith(".ko") else m + ".ko" for m in wanted]
keep = set()
stack = list(wanted)
while stack:
    m = stack.pop()
    if m in keep or m not in graph: continue
    keep.add(m)
    stack.extend(graph[m])
for path in glob.glob(os.path.join(moddir, "kernel", "**", "*.ko"), recursive=True):
    if os.path.basename(path) not in keep:
        os.remove(path)
for path in glob.glob(os.path.join(moddir, "*.bin")):
    os.remove(path)
open(dep, "w").write("\n".join(bymod[m] for m in keep if m in bymod) + "\n")
print("[GhostOS] Kept %d kernel modules in initramfs" % len(keep))
PY

# BusyBox applet symlinks
mkdir -p "${WORK}/rootfs/bin" "${WORK}/rootfs/sbin" "${WORK}/rootfs/usr/bin" "${WORK}/rootfs/usr/sbin" \
         "${WORK}/rootfs/etc" "${WORK}/rootfs/dev" "${WORK}/rootfs/proc" "${WORK}/rootfs/sys" \
         "${WORK}/rootfs/mnt" "${WORK}/rootfs/tmp"
mv "${WORK}/rootfs/bin/busybox.static" "${WORK}/rootfs/bin/busybox"
chmod +x "${WORK}/rootfs/bin/busybox"
for applet in sh ash mount umount cat ls dd fdisk blkid mkdir rm echo grep sed awk \
              poweroff reboot insmod modprobe mdev wget tar gunzip find head tail \
              cut sort uname dmesg ps cp mv chmod sync sleep true false test printf \
              base64 hexdump xxd losetup dc date; do
    ln -sf /bin/busybox "${WORK}/rootfs/bin/${applet}"
done
ln -sf /bin/busybox "${WORK}/rootfs/sbin/init"

cat > "${WORK}/rootfs/etc/os-release" <<'EOF'
NAME="GhostOS Bootstrap"
VERSION="1.0.0 (Phantom)"
ID=ghostos
ID_LIKE=android
PRETTY_NAME="GhostOS 1.0 Bootstrap / Installer (x86_64)"
HOME_URL="https://github.com/Defaultuesr/GhostOS"
EOF

cat > "${WORK}/rootfs/usr/bin/ghostos-install" <<'EOF'
#!/bin/sh
# GhostOS AOSP image installer (interactive, use with care!)
echo "=== GhostOS 1.0 Installer ==="
echo "This tool writes a GhostOS AOSP system image to a target block device."
echo "ALL DATA ON THE TARGET DEVICE WILL BE ERASED."
echo
echo "Available block devices:"
/bin/ls -l /dev/sd* /dev/nvme* /dev/vd* 2>/dev/null
echo
printf "Source image path (e.g. /mnt/ghostos/system.img): "
read -r SRC
[ -f "$SRC" ] || { echo "Image not found: $SRC"; exit 1; }
printf "Target device (e.g. /dev/sda): "
read -r DST
[ -b "$DST" ] || { echo "Not a block device: $DST"; exit 1; }
printf "Type YES to erase %s and write %s: " "$DST" "$SRC"
read -r CONFIRM
[ "$CONFIRM" = "YES" ] || { echo "Aborted."; exit 1; }
/bin/dd if="$SRC" of="$DST" bs=4M status=progress conv=fsync
/bin/sync
echo "Done. Remove the ISO and reboot into GhostOS."
EOF
chmod +x "${WORK}/rootfs/usr/bin/ghostos-install"

cat > "${WORK}/rootfs/init" <<'EOF'
#!/bin/sh
export PATH=/bin:/sbin:/usr/bin:/usr/sbin
mount -t proc proc /proc 2>/dev/null
mount -t sysfs sysfs /sys 2>/dev/null
mount -t devtmpfs devtmpfs /dev 2>/dev/null
mdev -s 2>/dev/null

for mod in isofs loop squashfs ext4 usb-storage sd_mod sr_mod virtio_blk ahci ata_piix xhci_hcd; do
    modprobe "$mod" 2>/dev/null
done
sleep 1
mdev -s 2>/dev/null

echo
echo "  ####  ###### #      #  ####  #   #  ####  ######       #     #  #####"
echo " #    # #      #      # #    #  # #  #    # #           #     # #     #"
echo " #      #####  #      # #    #   #   #    # #####       #     # #######"
echo " #  ### #      #      # #    #   #   #    # #           #     # #     #"
echo " #    # #      #      # #    #   #   #    # #            #   #  #     #"
echo "  ####  ###### ######   ####    #    ####  ######        ###   #     #"
echo
echo "  GhostOS 1.0.0 (Phantom) - Bootstrap / Installer (x86_64)"
echo "  AOSP base: android-17.0.0_r2 | https://github.com/Defaultuesr/GhostOS"
echo "  Type 'ghostos-install' to flash an AOSP system image, or 'blkid' to inspect disks."
echo

mkdir -p /mnt/ghostos
for dev in /dev/sr0 /dev/sr1 /dev/sda1 /dev/sdb1 /dev/vda1; do
    [ -b "$dev" ] || continue
    mount -o ro "$dev" /mnt/ghostos 2>/dev/null || continue
    if [ -f /mnt/ghostos/boot/ghostos/system.squashfs ]; then
        echo "[GhostOS] Found GhostOS live system on $dev"
        for part in system vendor product system_ext; do
            img="/mnt/ghostos/boot/ghostos/${part}.squashfs"
            [ -f "$img" ] && mount -t squashfs -o ro,loop "$img" "/mnt/${part}" 2>/dev/null
        done
        break
    fi
    umount /mnt/ghostos 2>/dev/null
done

exec /bin/sh
EOF
chmod +x "${WORK}/rootfs/init"

echo "[GhostOS] Building initramfs..."
python3 - "${WORK}/rootfs" <<'PY' | gzip -9 > "${WORK}/iso/boot/ghostos-initrd.img"
# Generate a newc CPIO initramfs with './'-relative names (required by Linux initramfs)
import os, stat, sys
root = sys.argv[1]
entries = []
for dirpath, dirnames, filenames in os.walk(root):
    for name in dirnames + filenames:
        full = os.path.join(dirpath, name)
        entries.append(("./" + os.path.relpath(full, root), full, os.lstat(full)))
entries.sort(key=lambda e: e[0])
out = bytearray()
def hdr(ino, mode, nlink, mtime, size, namesize):
    return ("070701%08x%08x%08x%08x%08x%08x%08x%08x%08x%08x%08x%08x%08x"
            % (ino, mode, 0, 0, nlink, mtime, size, 0, 0, 0, 0, namesize, 0)).encode()
def add(arc, mode, nlink, mtime, body, name):
    h = hdr(ino, mode, nlink, mtime, len(body), len(name))
    out.extend(h + name)
    out.extend(b"\0" * ((4 - (len(h) + len(name)) % 4) % 4))
    out.extend(body)
    out.extend(b"\0" * ((4 - len(body) % 4) % 4))
ino = 1
for arc, full, st in entries:
    mode, body = st.st_mode, b""
    if stat.S_ISLNK(mode):
        body = os.readlink(full).encode()
    elif stat.S_ISREG(mode):
        with open(full, "rb") as f:
            body = f.read()
    elif not stat.S_ISDIR(mode):
        continue
    nlink = 2 if stat.S_ISDIR(mode) else 1
    add(None, mode, nlink, int(st.st_mtime), body, arc.encode() + b"\0")
    ino += 1
h = hdr(0, 0, 1, 0, 0, 11)
out.extend(h + b"TRAILER!!!\0")
out.extend(b"\0" * ((4 - (len(h) + 11) % 4) % 4))
out.extend(b"\0" * 512)
sys.stdout.buffer.write(bytes(out))
PY

cat > "${WORK}/iso/boot/grub/grub.cfg" <<'EOF'
serial --unit=0 --speed=115200 --word=8 --parity=no --stop=1
terminal_input serial console
terminal_output serial console
set default=0
set timeout=5
set menu_color_normal=white/black
set menu_color_highlight=black/magenta

menuentry "GhostOS 1.0 Bootstrap / Installer (x86_64)" {
    linux /boot/ghostos-vmlinuz console=tty0 console=ttyS0,115200 rdinit=/init ghostos_mode=bootstrap
    initrd /boot/ghostos-initrd.img
}
menuentry "GhostOS 1.0 Bootstrap (serial console)" {
    linux /boot/ghostos-vmlinuz console=ttyS0,115200 rdinit=/init ghostos_mode=bootstrap
    initrd /boot/ghostos-initrd.img
}
EOF

mkdir -p "${WORK}/iso/boot/grub/i386-pc" "${WORK}/iso/EFI/BOOT"
grub-mkimage -O i386-pc-eltorito -p /boot/grub -o "${WORK}/iso/boot/grub/i386-pc/eltorito.img" \
    -d /usr/lib/grub/i386-pc biosdisk iso9660 normal boot linux configfile search search_label serial
grub-mkimage -O x86_64-efi -p /boot/grub -o "${WORK}/iso/boot/grub/efiboot.img" \
    -d /usr/lib/grub/x86_64-efi fat iso9660 part_gpt part_msdos normal boot linux configfile search search_label
mkdir -p "${WORK}/iso/EFI/BOOT"
cp "${WORK}/iso/boot/grub/efiboot.img" "${WORK}/iso/EFI/BOOT/BOOTX64.EFI"

ISOHYBRID_MBR="/usr/lib/grub/i386-pc/boot_hybrid.img"
[[ -f "$ISOHYBRID_MBR" ]] || ISOHYBRID_MBR="/usr/lib/ISOLINUX/isohdpfx.bin"

echo "[GhostOS] Creating hybrid ISO..."
xorriso -as mkisofs \
    -iso-level 3 -R -J -V GHOSTOSBOOT -A "GhostOS 1.0 Bootstrap" -publisher "GhostOS Project" \
    -b boot/grub/i386-pc/eltorito.img -no-emul-boot -boot-load-size 4 -boot-info-table \
    -eltorito-alt-boot -e boot/grub/efiboot.img -no-emul-boot \
    -isohybrid-mbr "$ISOHYBRID_MBR" -isohybrid-gpt-basdat \
    -o "${OUT}" "${WORK}/iso"

echo "[GhostOS] ISO created: ${OUT} ($(du -h "${OUT}" | cut -f1))"

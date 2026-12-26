#!/bin/sh
# Build the Pad 6's own build of linux-perpetua and its boot image: the
# kernel, the boot userspace (the legacy-LZ4 ramdisk image/init-boot --ramdisk
# writes, because the tablet has no init_boot partition), then the filesystem
# image/boot-tail packs with its modules, the firmware the image does not
# carry and tail/. No device access.
# Usage: build-boot.sh N [--name NAME] [BUILD-OPTIONS...]
#   (release <version>-devicesN-pipa, built unless it exists; writes the
#   vault's boot/boot-NAME.img, NAME defaulting to N)
set -eu
N=${1:?number}
shift
NAME=$N
if [ "${1:-}" = --name ]; then
	NAME=${2:?name}
	shift 2
fi
P=${PERPETUA_BUILD:-/mnt/development/denial-os/linux-perpetua-build}
V=${PHONEWAVE_VAULT:-/mnt/development/denial-os/device-vault}/pipa
K=${PHONEWAVE_KERNEL:-/mnt/development/denial-os/linux-perpetua}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TOP=$HERE/../../..
# The tablet's own boot_b (OS2.0.16.0.UMZCNXM, header v3 with the ramdisk in
# boot) is the template of the header and AVB footer. It is the stock image,
# 128 MiB, as flashed inside the 192 MiB boot partition, truncated to its
# 128 MiB AVB image size. The official V14.0.10.0 boot.img is the fallback.
TEMPLATE=$V/stock/boot.img
TEMPLATE_SHA256=c44a635af9848b796415fe09aff99318472d355508be912e24b296dbfccfbd11
OUT=$P/releases/devices-$N-pipa
# Vault images are never rewritten: a name is used once.
[ ! -e "$V/boot/boot-$NAME.img" ] ||
	{ echo "boot-$NAME.img is already in the vault; take a new name" >&2; exit 1; }
echo "$TEMPLATE_SHA256  $TEMPLATE" | sha256sum -c --quiet
[ -e "$OUT/manifest.json" ] || $P/tools/devices-build pipa "$N" "$@"
REL=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["release"])' "$OUT/manifest.json")

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir "$T/device"
[ ! -d "$HERE/tail" ] || cp -a "$HERE/tail/." "$T/device/"
# The firmware the tail carries (Adreno a650 microcode and zap shader, ADSP,
# CDSP, SLPI, QCA6390 Wi-Fi board data and Bluetooth patch, NT36532 Tianma
# touch firmware, AW88261 tuning, Venus, RX1665) is laid out in the vault as
# firmware/tail/; without the GPU and panel ones nothing lights up, so stop.
FW=$V/firmware/tail
[ -d "$FW" ] || { echo "$FW is missing: the tablet firmware is not in the vault yet" >&2; exit 1; }
(cd "$FW" && sha256sum -c --quiet SHA256SUMS)
mkdir -p "$T/device/firmware"
cp -a "$FW/." "$T/device/firmware/"
rm -f "$T/device/firmware/SHA256SUMS"

"$TOP/image/boot-tail" "$OUT" "$T/device" "$T/tail.erofs"
"$TOP/image/init-boot" "$T/ramdisk.lz4" --ramdisk

mkdir -p "$V/boot"
cd "$V/boot"
[ -e "kernel-Image-$N" ] || cp "$OUT/artifacts/Image" "kernel-Image-$N"
cmp -s "kernel-Image-$N" "$OUT/artifacts/Image" ||
	{ echo "kernel-Image-$N differs from release $N" >&2; exit 1; }
# No init_boot partition: the ramdisk follows the kernel in boot, the tail
# follows the ramdisk.
"$K/devices/boot/android-gki" boot "$TEMPLATE" "kernel-Image-$N" "boot-$NAME.img" \
	--ramdisk "$T/ramdisk.lz4" --tail "$T/tail.erofs"
sha256sum "boot-$NAME.img" >> SHA256SUMS
echo "built boot-$NAME.img ($REL)"

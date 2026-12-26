# Xiaomi Pad 6 (pipa, Tianma panel)

Model 23043RP34C (Wi-Fi, CN), Qualcomm SM8250-AC (Snapdragon 870, "kona").
The kernel is linux-perpetua's `pipa` device
(`arch/arm64/boot/dts/qcom/sm8250-xiaomi-pipa.dts`).

## Boot chain

Android 12 launch, stock Android 13/15/16 images: `boot` (Android boot header
**v3**, kernel and generic ramdisk), `vendor_boot`, `dtbo`. There is **no
`init_boot` partition**, so the shared boot userspace rides in `boot` as its
ramdisk: `image/init-boot --ramdisk` packs the legacy-LZ4 ramdisk into `boot`
behind the kernel, and `image/boot-tail` follows it as a filesystem (`--tail`).
The bootloader keeps booting the Kona MTP tree from `dtbo`; the kernel's FDT
handoff replaces it with the built-in Tianma tree.

`dtbo` is left untouched: the stock `dtbo_a`/`dtbo_b` overlays are not erased.
`boot_b` and the stock package's `boot.img` remain the recovery path; never
write both slots.

## Vault inputs

Everything private is supplied through the vault and is not committed:

- `$PHONEWAVE_VAULT/pipa/stock/boot.img`: the stock boot template (header v3,
  kernel + ramdisk) used by `image/boot-tail`/`devices/boot/android-gki`.
- `$PHONEWAVE_VAULT/pipa/firmware/tail/` with `SHA256SUMS`: the non-public
  firmware laid out for the tail's `firmware/` directory (ADSP/CDSP/SLPI/Venus
  firmware, Adreno a650 microcode/zap shader, QCA6390 Wi-Fi/Bluetooth files,
  NT36532 Tianma touch firmware, AW88261 tuning, RX1665 firmware).
- `$PHONEWAVE_VAULT/pipa/boot/`: output directory for built images and
  `SHA256SUMS`.

Firmware and proprietary images are not part of this repository.

## Build

`build-boot.sh N` builds release `devices-N-pipa` unless it already exists,
packs its modules, `boot/tail/` and the vault firmware with `image/boot-tail`,
writes the shared early userspace with `image/init-boot --ramdisk`, and packs
the result with linux-perpetua's `devices/boot/android-gki`:

    devices/pipa/boot/build-boot.sh N [--name NAME] [BUILD-OPTIONS...]

Environment overrides: `PERPETUA_BUILD`, `PHONEWAVE_VAULT`, `PHONEWAVE_KERNEL`
(defaults follow the shared Phonewave workstation layout). The output goes to
`$PHONEWAVE_VAULT/pipa/boot/boot-NAME.img` and is never rewritten: take a new
name for every image.

The build needs an aarch64 cross compiler, `mkfs.erofs`, `avbtool` and
`unpack_bootimg`; `devices-build` must have produced the release's
`manifest.json` first. Once `manifest.json` exists the script skips that step.

## Install

Write only the active slot's `boot` (`_a` at the moment), one partition at a
time, from fastboot:

    fastboot flash boot boot-NAME.img
    fastboot reboot

Return to the stock system by restoring the original `boot_a` image or running
the official flash package.

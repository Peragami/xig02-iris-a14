#!/bin/bash
# Apply the .23 stock-kernel unification to a fresh LineageOS 23.2 tree.
#
# Background: docs/kernel-23-fix.md
#   1. The turbo tree ships the .26 (5.4.259) prebuilt kernel, but this
#      device runs the .23 (5.4.233) vendor blobs. The kernel, DTB, DTBO
#      and both module sets must come from the .23 stock dump.
#   2. The .23 kernel needs its 42 first-stage modules in the vendor
#      ramdisk (the .26 kernel had them built in), so the ramdisk module
#      wiring must be added to BoardConfig.mk.
#   3. The build's default module strip step rewrites the stock modules
#      into files the stock kernel rejects (ENOEXEC in first-stage init),
#      so stripping is disabled for all prebuilt module sets.
#
# Usage (from the LineageOS tree root):
#   bash <repo>/tools/apply-kernel23-fix.sh <KERNEL23_DIR>
#
# KERNEL23_DIR layout (extracted from the stock .23 dump):
#   Image
#   dtb.img
#   dtbo.img
#   modules-ramdisk/5.4-gki/*.ko + modules.load
#   modules-vendor/5.4-gki/*.ko + modules.load
#
# Idempotent: safe to run more than once.
set -e

KDIR="${1:?usage: apply-kernel23-fix.sh <KERNEL23_DIR>}"
DEV=device/xiaomi/iris

[ -d "$DEV/prebuilts" ] || { echo "run from the LineageOS tree root"; exit 1; }
for f in "$KDIR/Image" "$KDIR/dtb.img" "$KDIR/dtbo.img" \
         "$KDIR/modules-ramdisk/5.4-gki/modules.load" \
         "$KDIR/modules-vendor/5.4-gki/modules.load"; do
  [ -f "$f" ] || { echo "missing input: $f"; exit 1; }
done

# Back up the tree's original prebuilts once.
[ -d ~/prebuilts-backup-26 ] || cp -a "$DEV/prebuilts" ~/prebuilts-backup-26

# Kernel / DTB / DTBO
cp "$KDIR/Image"   "$DEV/prebuilts/kernel"
cp "$KDIR/dtb.img" "$DEV/prebuilts/dtb/holi.dtb"
cp "$KDIR/dtbo.img" "$DEV/prebuilts/dtbo.img"

# Vendor modules
rm -f "$DEV/prebuilts/modules/"*.ko
cp "$KDIR/modules-vendor/5.4-gki/"*.ko "$DEV/prebuilts/modules/"
cp "$KDIR/modules-vendor/5.4-gki/modules.load" "$DEV/modules.load"

# First-stage (vendor ramdisk) modules
mkdir -p "$DEV/prebuilts/ramdisk-modules"
cp "$KDIR/modules-ramdisk/5.4-gki/"*.ko "$DEV/prebuilts/ramdisk-modules/"
cp "$KDIR/modules-ramdisk/5.4-gki/modules.load" "$DEV/ramdisk-modules.load"

# BoardConfig: ramdisk module wiring
if ! grep -q "BOARD_VENDOR_RAMDISK_KERNEL_MODULES" "$DEV/BoardConfig.mk"; then
cat >> "$DEV/BoardConfig.mk" <<'EOB'

# The stock .23 (5.4.233) kernel needs its first-stage modules in the
# vendor ramdisk (the .26 prebuilt had the platform drivers built in).
# Modules + load list are from the .23 dump. See docs/kernel-23-fix.md.
BOARD_VENDOR_RAMDISK_KERNEL_MODULES := $(wildcard $(DEVICE_PATH)/prebuilts/ramdisk-modules/*.ko)
BOARD_VENDOR_RAMDISK_KERNEL_MODULES_LOAD := $(strip $(shell cat $(DEVICE_PATH)/ramdisk-modules.load))
EOB
fi

# BoardConfig: never strip the stock modules (the strip step rewrites
# them into files the stock kernel rejects with ENOEXEC).
if ! grep -q "BOARD_DO_NOT_STRIP_VENDOR_RAMDISK_MODULES" "$DEV/BoardConfig.mk"; then
cat >> "$DEV/BoardConfig.mk" <<'EOB'

# The stock Xiaomi .23 modules are rejected by the stock kernel
# (ENOEXEC) after the build's default strip step rewrites their
# .symtab. Keep all prebuilt modules byte-identical to stock.
BOARD_DO_NOT_STRIP_VENDOR_RAMDISK_MODULES := true
BOARD_DO_NOT_STRIP_VENDOR_KERNEL_RAMDISK_MODULES := true
BOARD_DO_NOT_STRIP_VENDOR_MODULES := true
EOB
fi

echo "kernel23 fix applied:"
echo "  vendor .ko:  $(ls "$DEV/prebuilts/modules/"*.ko | wc -l)"
echo "  ramdisk .ko: $(ls "$DEV/prebuilts/ramdisk-modules/"*.ko | wc -l)"
strings "$DEV/prebuilts/kernel" | grep -m1 "Linux version" || true

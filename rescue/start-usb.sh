#!/bin/bash
# Starts the rescue system over USB, without a card. The tablet must be in USB boot mode (lsusb: 1f3a:efe8).
set -e; cd "$(dirname "$(realpath "$0")")/out"; grep ' usb/' SHA256SUMS | sha256sum -c --quiet; cd usb; F=${FEL:-sunxi-fel}
$F version || { echo "no tablet in USB boot mode found"; exit 1; }
$F -p uboot u-boot-usb.bin write 0x40080000 Image write 0x4fa00000 sun50i-a133-memopad-t4.dtb write 0x4fc00000 boot.scr write 0x4ff00000 rescue.cpio.zst
echo "Sent. After about 30 s: ./rescuessh"

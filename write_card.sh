#!/bin/bash
# Write sdcard.img to the SD card in the MXT USB reader. ERASES THE CARD.   sudo ./write_card.sh
set -e
cd "$(dirname "$(realpath "$0")")"
IMG=sdcard.img; WANT=MXT-USB_Storage_Device_130818v01-0:0; SECTORS=62333952
[ "$(id -u)" = 0 ] || { echo "Run with sudo."; exit 1; }
DEV=
for d in /sys/block/sd*; do
	n=${d##*/}
	[ "$(udevadm info -q property -n "$n" | sed -n 's/^ID_SERIAL=//p')" = "$WANT" ] && DEV=/dev/$n
done
[ -n "$DEV" ] || { echo "The card reader ($WANT) is not plugged in. Nothing written."; exit 1; }
[ "$(cat /sys/block/${DEV#/dev/}/removable)" = 1 ] || { echo "$DEV is not removable. Nothing written."; exit 1; }
[ "$(cat /sys/block/${DEV#/dev/}/size)" = "$SECTORS" ] || { echo "$DEV is not the 29.7 GB card. Nothing written."; exit 1; }
for m in $(lsblk -nrpo NAME "$DEV"); do ! findmnt -n "$m" >/dev/null || umount "$m"; done
echo "Writing $IMG to $DEV ($(lsblk -dno SIZE,MODEL $DEV))..."
dd if=$IMG of=$DEV bs=4M oflag=direct status=progress
sync; blockdev --flushbufs $DEV
echo "Checking what is on the card..."
cmp -n "$(stat -c %s $IMG)" $IMG $DEV && echo "CARD OK: written and verified."
partprobe $DEV 2>/dev/null || blockdev --rereadpt $DEV || true
udevadm settle; for m in $(lsblk -nrpo NAME "$DEV"); do ! findmnt -n "$m" >/dev/null || umount "$m"; done
echo "You can take the card out now."

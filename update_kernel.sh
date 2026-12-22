#!/bin/bash
# Install the kernel, device tree and modules from ../linux-mainline on the running tablet, over SSH.
# The previous kernel stays on /boot as Image.old and can be picked in U-Boot's menu ("Debian 13, previous kernel").
set -e
cd "$(dirname "$(realpath "$0")")"
K=../linux-mainline; SSH=../vendor_boot/tssh; REL=$(cat $K/include/config/kernel.release)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
make -s -C $K ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- INSTALL_MOD_PATH="$T" INSTALL_MOD_STRIP=1 modules_install
rm -f "$T/lib/modules/$REL/build"
./add_gpu_module.sh "$T"
tar -C "$T/lib/modules" --owner=0 --group=0 -cf - "$REL" | $SSH "sudo rm -rf /usr/lib/modules.new; sudo mkdir /usr/lib/modules.new && sudo tar -C /usr/lib/modules.new -xf - && sync"
$SSH "sudo tee /boot/Image.new >/dev/null" < $K/arch/arm64/boot/Image
$SSH "sudo tee /boot/a133.dtb.new >/dev/null" < $K/arch/arm64/boot/dts/allwinner/sun50i-a133-memopad-t4.dtb
a=$(sha256sum < $K/arch/arm64/boot/Image); b=$($SSH "sync; sudo sha256sum < /boot/Image.new")
[ "$a" = "$b" ] || { echo "Image was damaged on the way; nothing changed"; exit 1; }
$SSH "sudo sh -e" <<IN
cd /boot
mv -f Image Image.old; cp -f sun50i-a133-memopad-t4.dtb a133.dtb.old
mv -f Image.new Image; mv -f a133.dtb.new sun50i-a133-memopad-t4.dtb
rm -rf /usr/lib/modules/$REL; mv /usr/lib/modules.new/$REL /usr/lib/modules/; rmdir /usr/lib/modules.new
grep -q "label previous" extlinux/extlinux.conf || {
	printf 'label previous\n\tmenu label Debian 13, previous kernel\n\tkernel /Image.old\n\tfdt /a133.dtb.old\n'
	grep append extlinux/extlinux.conf | head -1
} >> extlinux/extlinux.conf
sync
IN
echo "kernel $REL installed; restart the tablet to use it"

#!/bin/bash
# base.tar (mmdebstrap) + files/ + kernel and modules -> sdcard.img. Needs no root: runs in a user namespace.
#   ./build_image.sh          (needs ../linux-mainline built with modules)
set -e
cd "$(dirname "$(realpath "$0")")"
export SSH_PUB=${SSH_PUB:-$PWD/files.ssh_pub}
if [ -z "$INNER" ]; then
	INNER=1 exec unshare --map-auto --map-root-user --mount --pid --fork "$(realpath "$0")"
fi
K=../linux-mainline; R=$PWD/work/root; B=$PWD/work/boot
rm -rf work; mkdir -p "$R" "$B/extlinux"
tar -xpf base.tar -C "$R" --numeric-owner --exclude='./dev/*'
cp -r --no-preserve=ownership files/. "$R/"; chmod 440 "$R/etc/sudoers.d/user"
sed -e '/^Signed-By:/,/END PGP/c\Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg' sources.build > "$R/etc/apt/sources.list.d/debian.sources"
rm -f "$R"/etc/apt/sources.list "$R"/etc/apt/sources.list.d/0000* "$R"/etc/ssh/ssh_host_*
: > "$R/etc/machine-id"; echo "${TZ_NAME:-Etc/UTC}" > "$R/etc/timezone"; ln -sf "/usr/share/zoneinfo/${TZ_NAME:-Etc/UTC}" "$R/etc/localtime"
echo 'en_US.UTF-8 UTF-8' > "$R/etc/locale.gen"; echo LANG=en_US.UTF-8 > "$R/etc/default/locale"
make -s -C $K ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- INSTALL_MOD_PATH="$R/usr" INSTALL_MOD_STRIP=1 modules_install
rm -f "$R"/usr/lib/modules/*/build
./add_gpu_module.sh "$R/usr"
mkdir -p "$R/usr/lib/firmware/silead"; cp ../adb_dump/firmware/gsl3676-memopad-t4.fw "$R/usr/lib/firmware/silead/"
mkdir -p "$R/usr/lib/firmware/xr829"; cp ../adb_dump/firmware/{boot_xr829,fw_xr829,sdd_xr829,fw_xr829_bt}.bin "$R/usr/lib/firmware/xr829/"
install -m 755 ../bluetooth/xr829_bt_up "$R/usr/sbin/"
mount --bind /proc "$R/proc" 2>/dev/null || mount -t proc proc "$R/proc"
mount -t tmpfs -o mode=755 tmpfs "$R/dev"; touch "$R/dev/null"; mount --bind /dev/null "$R/dev/null"
./make_gpu_deb.sh >/dev/null; cp a133-gpu.deb "$R/root/"
chroot "$R" /bin/bash -e <<'IN'
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
useradd -m -s /bin/bash -G sudo,adm,systemd-journal,video,render,input,audio,dialout user
install -d -m700 -o user -g user /home/user/.ssh
locale-gen >/dev/null
systemctl enable ssh systemd-networkd systemd-resolved systemd-timesyncd usb-gadget first-boot serial-getty@ttyS0
dpkg -i --force-confnew /root/a133-gpu.deb >/dev/null; rm /root/a133-gpu.deb
update-alternatives --set regulatory.db /lib/firmware/regulatory.db-upstream >/dev/null # our kernel doesn't know Debian's key
glib-compile-schemas /usr/share/glib-2.0/schemas
systemctl enable xr829-bluetooth bluetooth power-button
/usr/local/sbin/shrink-wallpapers # full-size ones block Lomiri for seconds at every turn
systemctl enable lomiri; systemctl disable weston 2>/dev/null # Weston: only if Lomiri fails
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target # not tested on this board
systemctl mask systemd-networkd-wait-online.service systemd-firstboot.service
visudo -c -q
IN
# public key only, without its comment
awk '{print $1,$2}' "$SSH_PUB" > "$R/home/user/.ssh/authorized_keys"
chroot "$R" chown user:user /home/user/.ssh/authorized_keys; chmod 600 "$R/home/user/.ssh/authorized_keys"
ln -sf ../run/systemd/resolve/stub-resolv.conf "$R/etc/resolv.conf"
umount "$R/dev/null" "$R/dev" "$R/proc"; rm -rf "$R"/var/cache/apt/*.bin "$R"/var/lib/apt/lists/*
cp $K/arch/arm64/boot/Image "$B/"; cp $K/arch/arm64/boot/dts/allwinner/sun50i-a133-memopad-t4.dtb "$B/"
cat > "$B/extlinux/extlinux.conf" <<'X'
default debian
timeout 10
label debian
	menu label Debian 13
	kernel /Image
	fdt /sun50i-a133-memopad-t4.dtb
	append root=PARTUUID=a1330001-02 rootwait rw console=tty0 console=ttyS0,115200 earlycon cma=256M clk_ignore_unused panic=10 loglevel=5
X
# MBR: the first 16 MiB stay free for a boot loader (plan step 5)
used=$(du -sm "$R" | cut -f1); root_mb=$((used * 13 / 10 + 300))
rm -f sdcard.img; truncate -s $((16 + 256 + root_mb + 1))M sdcard.img
printf 'label: dos\nlabel-id: 0xa1330001\nstart=16MiB, size=256MiB, type=83, bootable\nstart=272MiB, size=%sMiB, type=83\n' $root_mb | sfdisk -q sdcard.img
# boot partition: only ext4 features that U-Boot can read
mke2fs -q -t ext4 -O ^has_journal,^metadata_csum,^metadata_csum_seed,^orphan_file,^64bit -L boot -d "$B" -E offset=$((16<<20)) sdcard.img 256M
mke2fs -q -t ext4 -L root -d "$R" -E offset=$((272<<20)) sdcard.img ${root_mb}M
rm -rf work
echo "root ${used} MB; image:"; ls -las sdcard.img

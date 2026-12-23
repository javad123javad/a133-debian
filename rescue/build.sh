#!/bin/bash
# Builds the rescue system from Debian packages, our kernel and U-Boot. Needs no root and no card.
#   out/rescue-card.img.zst   write it to any card of 512 MB or more, only when needed
#   out/usb/                  the same system for start-usb.sh: over USB, without a card
# It runs completely in memory; the card can come out after the start. Nothing on it is changed by using it.
# SSH_PUB: the public key that may log in. Needs mmdebstrap, qemu-user (binfmt), zstd, cpio, mkimage, e2fsprogs.
set -eo pipefail; cd "$(dirname "$(realpath "$0")")"
export K=$(realpath "${K:-../../linux-mainline}") D=$(realpath "${D:-..}") FW=$(realpath "${FW:-../../firmware}") SSH_PUB=$(realpath "${SSH_PUB:-../files.ssh_pub}") INSTALLER=$(realpath "${INSTALLER:-../../ubuntu_touch/dualboot/install_emmc_1.sh}")
PK=systemd,systemd-sysv,udev,dbus,kmod,openssh-server,sudo,iproute2,iputils-ping,e2fsprogs,fdisk,util-linux,zstd,xz-utils,rsync,nano,less,procps,file,i2c-tools,evtest,mmc-utils
if [ -z "$INNER" ]; then
	mkdir -p out keys; [ -e keys/ssh_host_ed25519_key ] || ssh-keygen -q -t ed25519 -N '' -C rescue -f keys/ssh_host_ed25519_key   # stays the same for every build; not in git
	[ -e base.tar ] && [ -z "$FRESH" ] || { mmdebstrap --mode=unshare --arch=arm64 --variant=minbase --include=$PK --aptopt='Apt::Install-Recommends "false"' \
		--dpkgopt='path-exclude=/usr/share/doc/*' --dpkgopt='path-exclude=/usr/share/man/*' --dpkgopt='path-exclude=/usr/share/locale/*' \
		trixie base.new.tar - < $D/sources.build; mv base.new.tar base.tar; }
	INNER=1 exec unshare --map-auto --map-root-user --mount --pid --fork "$(realpath "$0")"
fi
R=$PWD/work/root; B=$PWD/work/boot; rm -rf work; mkdir -p "$R" "$B/extlinux" out/usb
tar -xpf base.tar -C "$R" --numeric-owner --exclude='./dev/*'
F=$D/files; for f in usr/local/sbin/usb-gadget etc/systemd/system/usb-gadget.service etc/systemd/network/10-usb.network etc/ssh/sshd_config.d/tablet.conf etc/udev/rules.d/60-emmc-readonly.rules etc/sudoers.d/user; do install -D -m "$(stat -c %a $F/$f)" $F/$f "$R/$f"; done
chmod 440 "$R/etc/sudoers.d/user"; rm -f "$R"/etc/ssh/ssh_host_*; install -m600 keys/ssh_host_ed25519_key "$R/etc/ssh/"; install -m644 keys/ssh_host_ed25519_key.pub "$R/etc/ssh/"
install -m755 init "$R/init"; cp -r --no-preserve=ownership files/. "$R/"; install -m755 $INSTALLER "$R/usr/local/sbin/"
rm -f "$R"/etc/machine-id "$R"/etc/apt/sources.list.d/0000*; echo a1330003a1330003a1330003a1330003 > "$R/etc/machine-id"	# fixed: same USB addresses every time
make -s -C $K ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- INSTALL_MOD_PATH="$PWD/work/mod" INSTALL_MOD_STRIP=1 modules_install
M=$(echo work/mod/lib/modules/*); V=$(strings $K/arch/arm64/boot/Image | sed -n 's/^Linux version \([^ ]*\) .*/\1/p' | head -1)
# git may have moved on since the kernel was built: the folder must have the kernel's own name
[ -n "$V" ]; [ "${M##*/}" = "$V" ] || { mv "$M" "work/mod/lib/modules/$V"; M=work/mod/lib/modules/$V; }
rm -f $M/build; rm -rf $M/kernel/sound $M/kernel/net $M/kernel/drivers/{net,media,gpu/drm/imagination,infiniband,staging,iio,scsi,ata,nvme}
mkdir -p "$R/usr/lib/modules"; cp -r $M "$R/usr/lib/modules/"; /sbin/depmod -b "$R/usr" $V 2>/dev/null || /sbin/depmod -b "$R" $V
mount --rbind /proc "$R/proc" 2>/dev/null || mount -t proc proc "$R/proc"; mount -t tmpfs -o mode=755 tmpfs "$R/dev"; touch "$R/dev/null"; mount --bind /dev/null "$R/dev/null"
chroot "$R" /bin/bash -e <<'IN'
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
useradd -m -s /bin/bash -G sudo,adm,systemd-journal,video,input,dialout user; install -d -m700 -o user -g user /home/user/.ssh
systemctl -q enable ssh systemd-networkd usb-gadget serial-getty@ttyS0 serial-getty@ttyGS0
systemctl -q mask systemd-networkd-wait-online systemd-firstboot apt-daily.timer apt-daily-upgrade.timer dpkg-db-backup.timer e2scrub_all.timer fstrim.timer sleep.target suspend.target
visudo -cq
IN
awk '{print $1,$2}' "$SSH_PUB" > "$R/home/user/.ssh/authorized_keys"; chroot "$R" chown user:user /home/user/.ssh/authorized_keys; chmod 600 "$R/home/user/.ssh/authorized_keys"
umount "$R/dev/null" "$R/dev"; umount -l "$R/proc"; rm -rf "$R"/var/{cache/apt,lib/apt/lists,log}/* "$R"/usr/share/{doc,man,locale,info}/*
(cd "$R"; find . -xdev -print0 | LC_ALL=C sort -z | cpio -0 -o -H newc --quiet) | zstd -q -T0 -15 > "$B/rescue.cpio.zst"
cp $K/arch/arm64/boot/Image "$B/"; cp $K/arch/arm64/boot/dts/allwinner/sun50i-a133-memopad-t4.dtb "$B/"
A="console=tty0 console=ttyS0,115200 earlycon cma=256M clk_ignore_unused panic=10 loglevel=5"
printf 'default rescue\ntimeout 10\nlabel rescue\n\tmenu label Rescue system\n\tkernel /Image\n\tfdt /sun50i-a133-memopad-t4.dtb\n\tinitrd /rescue.cpio.zst\n\tappend %s\n' "$A" > "$B/extlinux/extlinux.conf"
# Card: boot loader at sector 16, one partition from 16 MiB with ext4 features that U-Boot can read
mb=$(($(du -sm "$B" | cut -f1) + 40)); I=work/card.img; truncate -s $((16 + mb + 1))M $I
printf 'label: dos\nlabel-id: 0xa1330001\nstart=16MiB, size=%sMiB, type=83, bootable\n' $mb | /sbin/sfdisk -q $I
/sbin/mke2fs -q -t ext4 -O ^has_journal,^metadata_csum,^metadata_csum_seed,^orphan_file,^64bit -L rescue -d "$B" -E offset=$((16<<20)) $I ${mb}M
dd if=$FW/boot/u-boot-storage.bin of=$I bs=512 seek=16 conv=notrunc status=none
# USB: U-Boot finds this script in memory
printf 'setenv bootargs "%s"\nbooti ${kernel_addr_r} ${ramdisk_addr_r}:0x%x ${fdt_addr_r}\n' "$A" "$(stat -c %s "$B/rescue.cpio.zst")" > work/boot.cmd
${MKIMAGE:-mkimage} -A arm64 -T script -C none -d work/boot.cmd out/usb/boot.scr >/dev/null
cp "$B"/{Image,rescue.cpio.zst,sun50i-a133-memopad-t4.dtb} $FW/boot/u-boot-usb.bin out/usb/
zstd -q -f -T0 -10 $I -o out/rescue-card.img.zst; echo "system in memory: $(du -sm "$R" | cut -f1) MB, card image: $((16 + mb + 1)) MB"
rm -rf work; (cd out; sha256sum rescue-card.img.zst usb/* > SHA256SUMS); ls -l out out/usb

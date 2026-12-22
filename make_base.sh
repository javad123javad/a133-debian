#!/bin/bash
# Debian 13 with all packages -> base.tar (about 6 minutes, downloads from deb.debian.org). Needs mmdebstrap and
# qemu-user-static, not root. Mesa comes from trixie-backports (files/etc/apt/preferences.d/mesa-backports).
set -e
cd "$(dirname "$(realpath "$0")")"
PK=systemd,systemd-sysv,systemd-resolved,systemd-timesyncd,udev,dbus,libpam-systemd,openssh-server,sudo,kmod,iproute2,iputils-ping,ca-certificates,curl,nano,less,procps,psmisc,usbutils,i2c-tools,evtest,e2fsprogs,fdisk,cloud-guest-utils,locales,tzdata,bash-completion,apparmor,debian-archive-keyring,xz-utils,file,strace,htop
PK=$PK,weston,libgl1-mesa-dri,libegl1,libgles2,libvulkan1,libwayland-client0,vulkan-tools,mesa-utils,kmscube,seatd,dbus-user-session
mmdebstrap --mode=unshare --arch=arm64 --variant=minbase --include=$PK --aptopt='Apt::Install-Recommends "false"' \
	--dpkgopt='path-exclude=/usr/share/doc/*' --dpkgopt='path-include=/usr/share/doc/*/copyright' \
	--setup-hook='mkdir -p "$1/etc/apt/preferences.d"; cat > "$1/etc/apt/preferences.d/mesa-backports" < files/etc/apt/preferences.d/mesa-backports' \
	trixie base.new.tar - < sources.build
mv base.new.tar base.tar

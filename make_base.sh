#!/bin/bash
# Debian 13 with all packages, incl. Lomiri -> base.tar (about 15 minutes, downloads from deb.debian.org). Needs mmdebstrap and
# qemu-user-static, not root. Mesa comes from trixie-backports (files/etc/apt/preferences.d/mesa-backports).
set -e
cd "$(dirname "$(realpath "$0")")"
PK=systemd,systemd-sysv,systemd-resolved,systemd-timesyncd,udev,dbus,libpam-systemd,openssh-server,sudo,kmod,iproute2,iputils-ping,ca-certificates,curl,nano,less,procps,psmisc,usbutils,i2c-tools,evtest,e2fsprogs,fdisk,cloud-guest-utils,locales,tzdata,bash-completion,apparmor,debian-archive-keyring,xz-utils,file,strace,htop
PK=$PK,weston,libgl1-mesa-dri,libegl1,libgles2,libvulkan1,libwayland-client0,vulkan-tools,mesa-utils,kmscube,seatd,dbus-user-session
# Lomiri (Ubuntu Touch interface). Without recommended packages: those bring in LibreOffice, for one
PK=$PK,qmlscene,python3-pil,plymouth,plymouth-themes,lomiri,lomiri-desktop-session,lomiri-app-launch-tools,lomiri-calculator-app,lomiri-clock-app,lomiri-filemanager-app,lomiri-polkit-agent,polkitd,lomiri-keyboard-english,inotify-tools,xwayland,debian-lomiri-default-settings,kbd,mir-platform-graphics-gbm-kms,mir-platform-graphics-atomic-kms,mir-platform-input-evdev10,mir-platform-rendering-egl-generic,deviceinfo-tools,qtwayland5,iio-sensor-proxy,repowerd
PK=$PK,linux-sysctl-defaults,wpasupplicant,iw,wireless-regdb,iperf3,wireplumber,libspa-0.2-bluetooth,alsa-utils,alsa-ucm-conf,pulseaudio-utils
mmdebstrap --mode=unshare --arch=arm64 --variant=minbase --include=$PK --aptopt='Apt::Install-Recommends "false"' \
	--dpkgopt='path-exclude=/usr/share/doc/*' --dpkgopt='path-include=/usr/share/doc/*/copyright' \
	--setup-hook='mkdir -p "$1/etc/apt/preferences.d"; cat > "$1/etc/apt/preferences.d/mesa-backports" < files/etc/apt/preferences.d/mesa-backports' \
	trixie base.new.tar - < sources.build
mv base.new.tar base.tar

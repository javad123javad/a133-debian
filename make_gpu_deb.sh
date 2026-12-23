#!/bin/bash
# a133-gpu.deb: Vulkan driver (img-pvr), GPU firmware (vendor file: do not publish) and settings.
set -e
cd "$(dirname "$(realpath "$0")")"
T=work-deb; rm -rf $T; mkdir -p $T/DEBIAN $T/usr/lib/aarch64-linux-gnu $T/usr/lib/firmware
cp -r gpu-files/. $T/
aarch64-linux-gnu-strip --strip-unneeded -o $T/usr/lib/aarch64-linux-gnu/libvulkan_powervr_mesa.so \
	../gpu_ddk/img-pvr_build/build-aarch64-wayland/src/imagination/vulkan/libvulkan_powervr_mesa.so
cp ../gpu_ddk/dmabuf4/liba133-dmabuf4.so $T/usr/lib/aarch64-linux-gnu/
chmod 644 $T/usr/lib/aarch64-linux-gnu/*.so
cp ../vendor_boot/rootfs5/lib/firmware/rgx.fw.22.102.54.38 $T/usr/lib/firmware/
cat > $T/DEBIAN/control <<C
Package: a133-gpu
Version: ${VERSION:-0.$(date +%Y%m%d.%H%M)}
Architecture: arm64
Maintainer: local build <root@localhost>
Depends: libc6 (>= 2.38), libstdc++6, libgl1-mesa-dri, libegl1, libvulkan1, libwayland-client0, libwayland-server0
Section: local/libs
Priority: optional
Description: PowerVR GE8300 Vulkan driver and firmware for the Allwinner A133
 Needs the pvrsrvkm kernel module, which is installed together with the kernel.
C
printf '#!/bin/sh\nudevadm control --reload 2>/dev/null; udevadm trigger --name-match=pvr_sync 2>/dev/null\nexit 0\n' > $T/DEBIAN/postinst; chmod 755 $T/DEBIAN/postinst
find $T -type d -exec chmod 755 {} +; find $T/etc $T/usr -type f -exec chmod 644 {} +
dpkg-deb --root-owner-group -b $T a133-gpu.deb; rm -rf $T

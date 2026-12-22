#!/bin/bash
# Add pvrsrvkm.ko to an installed module tree.  add_gpu_module.sh DIR   (DIR/lib/modules/RELEASE exists)
set -e
D=$(realpath "$1"); cd "$(dirname "$(realpath "$0")")"
REL=$(cat ../linux-mainline/include/config/kernel.release); KO=../gpu_ddk/build/pvrsrvkm.ko
[ "$(modinfo -F vermagic $KO | cut -d' ' -f1)" = "$REL" ] || { echo "$KO was built for another kernel; rebuild it"; exit 1; }
mkdir -p "$D/lib/modules/$REL/extra"
aarch64-linux-gnu-strip -g -o "$D/lib/modules/$REL/extra/pvrsrvkm.ko" $KO
depmod -b "$D" "$REL"

# Debian 13 for an Allwinner A133 tablet (Memopad T4)

Scripts and settings that build an SD card image with Lomiri and the PowerVR GPU driver.
Written with the help of an AI (Claude).

- `rescue/build.sh`: a small rescue system that runs in memory, from any card or over USB
- `make_base.sh`: Debian packages; `make_gpu_deb.sh`: GPU driver package; `build_image.sh`: the image; `write_card.sh`: write it
- `files/`, `gpu-files/`: settings copied into the system

Kernel: branch `a133-wifi` of https://github.com/javad123javad/linux. GPU: `a133-pvrsrvkm`, `a133-img-pvr`, `a133-gpu-tests`.

Not included, and needed: the tablet's own firmware for GPU, touch, Wi-Fi and Bluetooth (not free to redistribute),
your SSH public key (`files.ssh_pub`), and neighbouring folders the scripts refer to. It won't build from this repository alone.
SSH access and passwordless sudo are meant for development: change them for everyday use.

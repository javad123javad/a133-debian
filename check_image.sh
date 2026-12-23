#!/bin/bash
export LC_ALL=C
# Compare sdcard.img with the running tablet: packages, services, our files. Needs no root.
cd "$(dirname "$(realpath "$0")")"; I="sdcard.img?offset=$((272<<20))"; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
get(){ debugfs -R "cat $1" "$I" 2>/dev/null; }
get /var/lib/dpkg/status | awk '/^Package:/{p=$2} /^Status:.* installed$/{print p}' | sort -u > $T/image
../vendor_boot/tssh "dpkg-query -W -f '\${db:Status-Abbrev} \${Package}\n' | awk '\$1==\"ii\"{print \$2}'" | sort -u > $T/tablet
echo "packages: image $(wc -l < $T/image), tablet $(wc -l < $T/tablet)"
echo "only on the tablet: $(comm -13 $T/image $T/tablet | paste -sd' ')"; echo "only in the image: $(comm -23 $T/image $T/tablet | paste -sd' ')"
echo "started at boot: $(debugfs -R 'ls -p /etc/systemd/system/multi-user.target.wants' "$I" 2>/dev/null | cut -d/ -f6 | grep -E 'lomiri|weston|repowerd' | paste -sd' ')"
for f in /etc/systemd/system/{urfkill.service,suspend.target}; do echo "$f $(debugfs -R "stat $f" "$I" 2>/dev/null | grep -o 'Fast link dest.*')"; done
bad=0; while read -r f; do cmp -s "files/$f" <(get "/$f") || { echo "differs: $f"; bad=1; }; done < <(cd files; find . -type f | cut -c3-); [ $bad = 0 ] && echo "our files: all in the image"
for f in /usr/lib/aarch64-linux-gnu/liba133-dmabuf4.so /usr/share/glib-2.0/schemas/gschemas.compiled; do echo "$f $(get $f | wc -c) bytes"; done
e2fsck -fn "$I" >/dev/null 2>&1; echo "file system check: $?"

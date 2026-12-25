#!/usr/bin/env bash
# cmx_build_debian.sh - build Debian armhf + XFCE + VNC as an ext4 image (PC side only)
# NOTE AdrGos: Here the sources -> https://wiki.debian.org/ChrootOnAndroid
set -eu
cd ~/Downloads
sudo apt install -y debootstrap qemu-user-static binfmt-support e2fsprogs
W=cmx_debian; sudo rm -rf $W; mkdir -p $W; cd $W
R=$PWD/rootfs

# bookworm is the newest Debian that still supports a 3.3 kernel's syscalls reasonably well;
# newer releases may need kernel features this tablet lacks
sudo debootstrap --arch=armhf --foreign --variant=minbase bookworm "$R" http://deb.debian.org/debian
sudo cp /usr/bin/qemu-arm-static "$R/usr/bin/"
sudo chroot "$R" /debootstrap/debootstrap --second-stage

sudo tee "$R/etc/apt/sources.list" >/dev/null <<'EOT'
deb http://deb.debian.org/debian bookworm main
deb http://deb.debian.org/debian-security bookworm-security main
EOT
echo cmx-debian | sudo tee "$R/etc/hostname" >/dev/null
echo "nameserver 8.8.8.8" | sudo tee "$R/etc/resolv.conf" >/dev/null

for m in proc sys dev; do sudo mount --bind /$m "$R/$m"; done
sudo chroot "$R" /bin/bash -c '
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
apt-get update
apt-get install -y --no-install-recommends sudo nano wget ca-certificates iproute2 iputils-ping \
  xfce4 xfce4-terminal tigervnc-standalone-server dbus-x11 xfonts-base fonts-dejavu-core
useradd -m -s /bin/bash -G sudo tab
echo "tab:tablet" | chpasswd
apt-get clean
rm -rf /var/lib/apt/lists/*
'
for m in dev sys proc; do sudo umount "$R/$m"; done
sudo rm -f "$R/usr/bin/qemu-arm-static"

echo "== size =="; sudo du -sm "$R"
sudo dd if=/dev/zero of=debian.img bs=1M count=3500 status=none
sudo mkfs.ext4 -q -F -b 4096 -O ^metadata_csum,^64bit,^orphan_file -d "$R" debian.img
gzip -1 -k -f debian.img
ls -l debian.img debian.img.gz

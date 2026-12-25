#!/usr/bin/env bash
set -eu
BB=/system/bin/busybox
cd ~/Downloads/cmx_debian
R=$PWD/rootfs
sudo cp /usr/bin/qemu-arm-static "$R/usr/bin/"
for m in proc sys dev; do sudo mount --bind /$m "$R/$m"; done
sudo chroot "$R" /bin/bash -c '
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
apt-get update
apt-get install -y --no-install-recommends xserver-xorg-core xserver-xorg-video-fbdev \
  xserver-xorg-input-libinput xserver-xorg-input-evdev xinit evtest
apt-get clean; rm -rf /var/lib/apt/lists/*
mkdir -p /etc/X11
cat > /etc/X11/xorg.conf <<XEOF
Section "ServerFlags"
  Option "AutoAddDevices" "false"
  Option "AutoEnableDevices" "false"
EndSection
Section "Device"
  Identifier "fb"
  Driver "fbdev"
  Option "fbdev" "/dev/graphics/fb0"
EndSection
Section "Monitor"
  Identifier "m"
EndSection
Section "Screen"
  Identifier "s"
  Device "fb"
  Monitor "m"
  DefaultDepth 24
EndSection
Section "InputDevice"
  Identifier "touch"
  Driver "libinput"
  Option "Device" "/dev/input/event4"
EndSection
Section "ServerLayout"
  Identifier "l"
  Screen 0 "s"
  InputDevice "touch" "CorePointer"
EndSection
XEOF
'
for m in dev sys proc; do sudo umount "$R/$m"; done
sudo rm -f "$R/usr/bin/qemu-arm-static"
sudo rm -f debian2g.img debian2g.img.gz
sudo dd if=/dev/zero of=debian2g.img bs=1M count=2048 status=none
sudo mkfs.ext4 -q -F -b 4096 -O ^metadata_csum,^64bit,^orphan_file -d "$R" debian2g.img
sudo gzip -1 -f -k debian2g.img; sudo chown $USER debian2g.img.gz
ls -l debian2g.img.gz

# tablet side: make sure nothing is mounted, push, unpack to a NEW file, swap only on success
adb wait-for-device; adb root >/dev/null; sleep 2; adb wait-for-device
[ "$(adb shell "$BB mount" | grep -c debian)" -gt 0 ] && { echo "Debian still mounted, reboot the tablet first"; exit 1; }
adb push debian2g.img.gz /mnt/nandj/debian_new.img.gz
adb shell "$BB gunzip -c /mnt/nandj/debian_new.img.gz > /mnt/nandj/debian_new.img && echo UNPACK_OK; sync; ls -l /mnt/nandj/debian_new.img"
adb shell "[ -s /mnt/nandj/debian_new.img ] && $BB mv /mnt/nandj/debian_new.img /mnt/nandj/debian.img; rm -f /mnt/nandj/debian_new.img.gz; sync; ls -l /mnt/nandj/"
adb push ~/Downloads/layerfix /data/local/tmp/layerfix >/dev/null
adb shell "chmod 755 /data/local/tmp/layerfix"

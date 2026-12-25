#!/usr/bin/env bash
adb root >/dev/null; sleep 2; adb wait-for-device
adb shell '
echo "== framebuffer =="; ls -l /dev/graphics/ /dev/fb* 2>&1
cat /sys/class/graphics/fb0/virtual_size /sys/class/graphics/fb0/bits_per_pixel /sys/class/graphics/fb0/stride 2>&1
echo "== tty / vt =="; ls -l /dev/tty0 /dev/tty1 /dev/console 2>&1
echo "== input =="; ls -l /dev/input/; for i in 0 1 2 3 4; do echo event$i: $(cat /sys/class/input/input$i/name 2>/dev/null); done
echo "== wifi =="; getprop init.svc.wpa_supplicant; /system/bin/busybox ifconfig wlan0 | head -3
echo "== internet from chroot =="; /system/bin/busybox chroot /mnt/debian /bin/ping -c1 -W3 8.8.8.8 2>&1 | tail -2
echo "== services using the screen =="; getprop init.svc.bootanim; getprop init.svc.surfaceflinger
'

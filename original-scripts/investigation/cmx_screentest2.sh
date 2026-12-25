#!/usr/bin/env bash
BB=/system/bin/busybox
adb root >/dev/null; sleep 2; adb wait-for-device
echo "== display driver info (read-only) =="
adb shell "ls -l /dev/disp /dev/graphics 2>&1 | $BB head -20
for f in name blank state mode virtual_size bits_per_pixel pan; do echo fb0/\$f: \$(cat /sys/class/graphics/fb0/\$f 2>&1); done
ls /sys/class/disp /sys/class/graphics 2>&1 | $BB head -30
cat /sys/class/backlight/*/brightness 2>&1 | $BB head -3"
echo
echo ">>> STEP 1: Android is still running. Look at the screen, then press Enter <<<"
read -r _
adb shell "stop zygote; stop bootanim; stop surfaceflinger; sleep 2; echo 0 > /sys/class/graphics/fb0/blank"
echo ">>> STEP 2: filling fb0 with opaque WHITE. Press Enter when you looked at the screen <<<"
adb shell "$BB dd if=/dev/zero bs=3072 count=1024 2>/dev/null | $BB tr '\\000' '\\377' | $BB dd of=/dev/graphics/fb0 bs=3072 2>&1"
read -r _
echo ">>> STEP 3: filling fb1 with opaque white. Press Enter when you looked <<<"
adb shell "$BB dd if=/dev/zero bs=3072 count=1024 2>/dev/null | $BB tr '\\000' '\\377' | $BB dd of=/dev/graphics/fb1 bs=3072 2>&1"
read -r _
adb shell "dmesg | $BB tail -25"
echo "== restoring Android =="
adb shell "sync; $BB reboot -f"

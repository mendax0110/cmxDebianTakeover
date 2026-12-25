#!/usr/bin/env bash
BB=/system/bin/busybox
adb root >/dev/null; sleep 2; adb wait-for-device
M=$(adb shell "$BB mount" | grep -c debian)
[ "$M" -gt 0 ] && { echo "Debian is mounted, aborting"; exit 1; }
adb shell "stop zygote; stop bootanim; stop surfaceflinger; sleep 2
$BB dd if=/dev/urandom of=/dev/graphics/fb0 bs=3072 count=1024 2>&1"
echo ">>> Look at the TABLET screen: is there colored noise? <<<"
sleep 5
echo ">>> Touch and drag on the screen now (about 10 s) <<<"
adb shell "$BB timeout -t 10 $BB od -A x -t x1 /dev/input/event4 2>&1 | $BB head -20"
echo "== restoring Android =="
adb shell "sync; $BB reboot -f"

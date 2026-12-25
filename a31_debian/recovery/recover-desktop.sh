#!/usr/bin/env bash
# PC-side manual recovery helper for the A31 Debian desktop.
# It does NOT reboot, change persistent startup,
# alter Wi-Fi, or start SSH.
set -euo pipefail

HELPER="${HOME}/Downloads/layerfix"

command -v adb >/dev/null || { echo "adb not found"; exit 1; }
[[ -x "$HELPER" ]] || { echo "Missing executable: $HELPER"; exit 1; }

echo "Checking ADB..."
adb wait-for-device
adb root >/dev/null
adb wait-for-device

echo "Checking Debian mount..."
adb shell 'grep " /mnt/debian " /proc/mounts' >/dev/null || {
  echo "Debian is not mounted at /mnt/debian."
  echo "Mount /mnt/nandj and the existing debian.img using the guide first."
  exit 1
}

echo "Stopping Android display services..."
adb shell 'stop bootanim; stop zygote; stop surfaceflinger; sleep 2'

echo "Installing original layerfix helper..."
adb push "$HELPER" /data/local/tmp/layerfix
adb shell 'chmod 755 /data/local/tmp/layerfix'

echo "Reading current layer state..."
adb shell '/data/local/tmp/layerfix'

echo "Reattaching framebuffer to Allwinner display layer..."
adb shell '/data/local/tmp/layerfix set'

echo "Checking Xorg..."
if ! adb shell 'ps | grep "[X]org"' | grep -q Xorg; then
  echo "Starting Xorg..."
  adb shell '
    /system/bin/busybox chroot /mnt/debian /usr/lib/xorg/Xorg :0 vt1 \
      -novtswitch -keeptty -nolisten tcp -ac -noreset \
      -logfile /tmp/Xorg.0.log \
      >/data/local/tmp/xorg.out 2>&1 &
  '
  sleep 5
else
  echo "Xorg already appears to be running; not starting a duplicate."
fi

echo "Checking XFCE..."
if ! adb shell 'ps | grep "[x]fce4-session"' | grep -q xfce4-session; then
  echo "Starting XFCE..."
  adb shell '
    /system/bin/busybox chroot /mnt/debian /usr/bin/su tab -c \
      "export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin; export DISPLAY=:0; /usr/bin/startxfce4" \
      >/data/local/tmp/xfce.out 2>&1 &
  '
  sleep 8
else
  echo "XFCE session already appears to be running; not starting a duplicate."
fi

echo "Recovery commands completed. Check the tablet panel and touchscreen."
echo "If blank, inspect /data/local/tmp/layerfix.log, xorg.out and /mnt/debian/tmp/Xorg.0.log."

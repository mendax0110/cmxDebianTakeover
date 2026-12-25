# Manual recovery over USB

Use this when the tablet does not end up in the Debian desktop. Run all commands on the PC.

## 1. See where it stopped

```sh
adb devices
adb root && adb wait-for-device
adb shell 'tail -30 /data/local/tmp/debian-boot.log; tail -30 /data/local/tmp/wifi-handover.log'
adb shell 'grep -E "nandj|debian" /proc/mounts; ps | grep -E "Xorg|xfce|wpa|dropbear"'
```

## 2. Run the boot script again

If the log ends with "Startup already running or lock exists" and no `debian-boot` process is running, remove the lock first:

```sh
adb shell rmdir /data/local/tmp/debian-boot.lock
```

Then:

```sh
adb shell '/system/bin/sh /system/bin/debian-boot'
```

## 3. Black screen although Xorg is running

```sh
adb shell '/system/bin/layerfix'       # read only
adb shell '/system/bin/layerfix set'   # screen flashes white
```

## 4. Desktop fails to start

```sh
adb shell 'cat /data/local/tmp/xorg.out; tail -30 /mnt/debian/tmp/Xorg.0.log; cat /data/local/tmp/xfce.out'
```

## 5. Go back to Android only

```sh
adb remount
adb shell 'cp /system/bin/preinstall.sh.bak /system/bin/preinstall.sh'
adb reboot
```

To turn Debian at boot on again, push `final/preinstall.sh` to `/system/bin/` and `chmod 755` it.

## recover-desktop.sh

An older helper that only brings the display back. It needs Debian already mounted and `layerfix` at `~/Downloads/layerfix`. Prefer step 2.

Do not format or delete anything on `nandj`: it holds `debian.img`.

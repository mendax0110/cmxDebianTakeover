# Debian on the A31  CMX tablet:


## Summary

Android 4.2.2 boots, then a hook starts Debian 12 (armhf) in a chroot, hands Wi-Fi to Debian, starts SSH, stops Android's display and runs Xorg with XFCE. Android still provides the kernel, drivers and boot process.

## Hardware

| Item | Value |
| --- | --- |
| SoC | Allwinner A31, 32-bit ARM |
| Kernel | Linux 3.3.0 (2013) |
| Display | `/dev/graphics/fb0`, 768x1024 |
| Touch | Goodix, `/dev/input/event4` |
| Image | `/mnt/nandj/debian.img`, 2 GiB ext4 on a FAT partition |
| User | `tab` (UID 1000) |


**Tablet prerequisites:**  you will need root `adb` over USB, `/system/bin/busybox`, and the `preinstall` service in `init.rc`.

Set `BUNDLE` to wherever this folder is:

```sh
BUNDLE=~/Downloads/a31_debian
sudo apt install debootstrap qemu-user-static binfmt-support e2fsprogs adb gcc-arm-linux-gnueabihf
mkdir -p ~/a31-build && cd ~/a31-build
R=$PWD/rootfs
```

### 1. Build the root filesystem

```sh
sudo debootstrap --arch=armhf --foreign --variant=minbase bookworm "$R" http://deb.debian.org/debian
sudo cp /usr/bin/qemu-arm-static "$R/usr/bin/"
sudo chroot "$R" /debootstrap/debootstrap --second-stage
printf '%s\n' 'deb http://deb.debian.org/debian bookworm main' \
  'deb http://deb.debian.org/debian-security bookworm-security main' | sudo tee "$R/etc/apt/sources.list"
echo 'nameserver 8.8.8.8' | sudo tee "$R/etc/resolv.conf"
echo '127.0.0.1 localhost cmx-debian' | sudo tee "$R/etc/hosts"
for m in proc sys dev; do sudo mount --bind /$m "$R/$m"; done
sudo chroot "$R" /bin/bash
```

Inside the chroot:

```sh
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
apt-get update
apt-get install -y --no-install-recommends sudo nano wget ca-certificates iproute2 iputils-ping \
  xfce4 xfce4-terminal dbus-x11 xfonts-base fonts-dejavu-core \
  xserver-xorg-core xserver-xorg-video-fbdev xserver-xorg-input-evdev xinit evtest \
  wpasupplicant isc-dhcp-client dropbear-bin
groupadd -g 3003 aid_inet; groupadd -g 3004 aid_net_raw
useradd -m -s /bin/bash -G sudo,aid_inet,aid_net_raw tab
passwd tab
usermod -aG aid_inet,aid_net_raw root
echo 'APT::Sandbox::User "root";' > /etc/apt/apt.conf.d/99android
mkdir -p /etc/dropbear
dropbearkey -t ed25519 -f /etc/dropbear/dropbear_ed25519_host_key
apt-get clean
exit
```

### 2. Configure screen, Wi-Fi and SSH

```sh
sudo mkdir -p "$R/etc/X11"
sudo cp "$BUNDLE/config/xorg.conf" "$R/etc/X11/"

# type the Wi-Fi password when it waits
# NOTE AdrGos: replace NETWORK with your desired network
sudo chroot "$R" wpa_passphrase NETWORK | grep -v '#psk' |
  sudo tee "$R/etc/wpa_supplicant/wpa_supplicant.conf" >/dev/null
sudo chmod 600 "$R/etc/wpa_supplicant/wpa_supplicant.conf"

[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -t ed25519
sudo install -d -m 700 -o 1000 -g 1000 "$R/home/tab/.ssh"
sudo install -m 600 -o 1000 -g 1000 ~/.ssh/id_ed25519.pub "$R/home/tab/.ssh/authorized_keys"
```

### 3. Pack the image

```sh
for m in dev sys proc; do sudo umount "$R/$m"; done
sudo rm "$R/usr/bin/qemu-arm-static"
dd if=/dev/zero of=debian2g.img bs=1M count=2048
sudo mkfs.ext4 -F -b 4096 -O ^metadata_csum,^64bit,^orphan_file -d "$R" debian2g.img
gzip -1 -k debian2g.img
```

### 4. Upload it

Disable Debian at boot first (see *Getting Android back*).

```sh
adb root && adb wait-for-device
adb shell 'mkdir -p /mnt/nandj; grep -q " /mnt/nandj " /proc/mounts || mount -t vfat /dev/block/nandj /mnt/nandj'
adb push debian2g.img.gz /mnt/nandj/debian_new.img.gz
adb shell 'busybox gunzip -c /mnt/nandj/debian_new.img.gz > /mnt/nandj/debian_new.img && sync && echo OK'
adb shell 'ls -l /mnt/nandj/debian_new.img'   # expect 2147483648
```

Only if both checks pass, swap the images. This replaces `debian.img.old`, so copy that to the PC first if you want it.

```sh
adb shell 'cd /mnt/nandj && { [ ! -f debian.img ] || mv debian.img debian.img.old; } && mv debian_new.img debian.img && sync'
```

### 5. Install the boot scripts

Build the `layerfix` binary:

```sh
arm-linux-gnueabihf-gcc -static -O2 -o layerfix "$BUNDLE/source/layerfix.c"
```

```sh
cd "$BUNDLE/final"
adb root && adb wait-for-device && adb remount
for f in debian-boot wifi-handover.sh layerfix preinstall.sh; do
  adb push "$f" /system/bin/ && adb shell chmod 755 /system/bin/$f
done
adb reboot
```

After about 3 minutes:

```sh
adb shell 'tail -30 /data/local/tmp/debian-boot.log; tail -30 /data/local/tmp/wifi-handover.log'
ssh tab@192.168.100.61 'uptime; pgrep -a Xorg; pgrep -a xfce4-session'
```

## Boot sequence

1. `init.rc` starts `preinstall` once Android has booted.
2. `preinstall.sh` applies hardening and launches `debian-boot` in the background.
3. `debian-boot` mounts `nandj`, the image, `/proc`, `/sys`, `/dev` and `devpts`.
4. `wifi-handover.sh` stops Android's supplicant, connects, gets an address and starts Dropbear. If it fails, the desktop still starts.
5. Android's display services stop, `layerfix set` runs, then Xorg and XFCE start.

## Original scripts

Copies are in `original-scripts/`. They are the history of what i did, not the recommended path:

| Script | What it did |
| --- | --- |
| `build/prepare.sh` | First Debian build with `debootstrap`, XFCE and VNC |
| `build/script.sh` | Loop mount and chroot test with a 16 MB image |
| `build/prep.sh` | Repacked at 2 GB and pushed to the tablet |
| `build/cmx_xorg_all.sh` | Added Xorg, repacked and replaced the image |
| `build/cmx_push_chunks.sh` | Uploaded the image in 20 MB parts |
| `investigation/check.sh` | Checked mainline U-Boot and Linux support |
| `investigation/cmx_fbcheck.sh`, `cmx_screentest*.sh` | Screen tests; the screen tests reboot the tablet |

`prepare.sh` creates `tab` with a `tablet` default passowrd. Change it after any build from that script: `ssh -t tab@192.168.100.61 passwd`.

## Backup over SSH

Run on the PC. It asks for `tab`'s password because `sudo` needs it.

```sh
mkdir -p ~/a31-backup && cd ~/a31-backup
F=debian-rootfs-$(date +%F).tar.gz
printf 'tab password on tablet: '; read -rs P; echo
(umask 077; printf '%s\n' "$P" | ssh -i ~/.ssh/id_ed25519 tab@192.168.100.61 \
  "sudo -S -p '' tar -C / --one-file-system --numeric-owner --exclude='./tmp/*' -cpzf - ." > "$F")
echo "tar exit code: $?"; unset P
gzip -t "$F" && echo ARCHIVE OK
```

**The archive contains Wi-Fi settings, keys and password hashes, so keep it private.** 
It is a file backup, not an image: unpack it with `sudo tar --numeric-owner -xpzf` into an empty folder, then pack and upload as above.

## How layerfix was worked out

Xorg drew into `/dev/graphics/fb0` but the panel stayed black. On Allwinner, the display engine (`/dev/disp`) decides which memory each screen layer shows.

| Clue gathered | Where it was |
| --- | --- |
| Framebuffer, input devices, screen services | `cmx_fbcheck.sh` |
| Noise and white-fill tests | `cmx_screentest.sh`, `cmx_screentest2.sh` |
| Android graphics libraries | `a31-graphics/`, `cmx_disp/` |
| Display driver source | `lichee-a31/drivers/video/sun6i/disp/dev_disp.c`, `lichee-a31/include/linux/drv_display.h` |

`layerfix` then does three things:

1. Gets the layer handle from `fb0` (`FBIOGET_LAYER_HDL_0`, `0x4700`). It returns `100`.
2. Reads the layer from `/dev/disp` (`DISP_CMD_LAYER_GET_FB`, `0x45`): 768x1024, format 10.
3. Sets the layer address to the framebuffer's memory and writes it back (`DISP_CMD_LAYER_SET_FB`, `0x44`).

Without `set` it only reads. With `set` it also fills the screen white. 

## Problems and fixes

| Problem | Cause | Fix |
| --- | --- | --- |
| Image missing after reboot | `nandj` not mounted | Boot script mounts it |
| Black screen | Display layer detached | `layerfix set` |
| Wi-Fi stuck on authenticating | Probably two supplicants competing | Stop `p2p_supplicant`, then start Debian's |
| Chroot lacks hardware nodes | Debian `/dev` was not Android's | Bind it again |
| Loop device not found | It is under `/dev/block` | Rewrite the `losetup -f` path |
| OpenSSH did not run | Old kernel (seccomp, per notes) | Dropbear |

## Getting Android back

```sh
adb root && adb wait-for-device && adb remount
adb shell 'cp /system/bin/preinstall.sh.bak /system/bin/preinstall.sh'
adb reboot
```
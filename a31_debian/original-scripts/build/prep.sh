cd ~/Downloads
cat > cmx_push_debian.sh <<'EOF'
#!/usr/bin/env bash
# cmx_push_debian.sh - repack at 2 GB, push, unpack on tablet, test chroot with real Debian
set -eu
BB=/system/bin/busybox
cd ~/Downloads/cmx_debian || exit 1

echo "== repack 2 GB image =="
sudo rm -f debian2g.img debian2g.img.gz
sudo dd if=/dev/zero of=debian2g.img bs=1M count=2048 status=none
sudo mkfs.ext4 -q -F -b 4096 -O ^metadata_csum,^64bit,^orphan_file -d rootfs debian2g.img
sudo gzip -1 -f -k debian2g.img
sudo chown $USER debian2g.img.gz
ls -l debian2g.img.gz

adb wait-for-device; adb root >/dev/null; sleep 2; adb wait-for-device
adb shell "df /mnt/nandj | tail -1"

echo "== push (about 1 min) =="
adb push debian2g.img.gz /mnt/nandj/debian.img.gz

echo "== unpack on tablet (about 9 min, no output until done) =="
adb shell "$BB gunzip -c /mnt/nandj/debian.img.gz > /mnt/nandj/debian.img; echo gunzip_exit=\$?; sync; ls -l /mnt/nandj/debian.img"
adb shell "rm -f /mnt/nandj/debian.img.gz; sync"

echo "== mount + chroot test =="
adb shell "mkdir -p /mnt/debian
$BB umount /mnt/debian/proc /mnt/debian/dev /mnt/debian/sys /mnt/debian 2>/dev/null
$BB losetup -d /dev/block/loop1 2>/dev/null
$BB losetup /dev/block/loop1 /mnt/nandj/debian.img && $BB mount -t ext4 /dev/block/loop1 /mnt/debian; echo mount_exit=\$?
$BB mount -o bind /proc /mnt/debian/proc; $BB mount -o bind /dev /mnt/debian/dev; $BB mount -o bind /sys /mnt/debian/sys
$BB chroot /mnt/debian /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin /bin/bash -c 'cat /etc/debian_version; uname -r; df -h / | tail -1; free -m | head -2'
echo chroot_exit=\$?"
EOF
chmod +x cmx_push_debian.sh
bash -x ./cmx_push_debian.sh 2>&1 | tee push_debian.log

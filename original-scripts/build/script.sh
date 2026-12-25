cd ~/Downloads
cat > cmx_chroot_test.sh <<'EOF'
#!/usr/bin/env bash
# cmx_chroot_test.sh - tiny ext4 image, loop mount + chroot on the tablet
set -u
BB=/system/bin/busybox
cd ~/Downloads || exit 1
W=cmx_chroot_test; rm -rf $W; mkdir -p $W/root/bin $W/root/proc $W/root/dev $W/root/sys; cd $W || exit 1

SRC=$(ls ~/Downloads/cmx_fix_*/bin/busybox | head -1)
cp "$SRC" root/bin/busybox; chmod 755 root/bin/busybox
ln -s busybox root/bin/sh

dd if=/dev/zero of=test.img bs=1M count=16 status=none
mkfs.ext4 -q -F -b 4096 -O ^metadata_csum,^64bit,^orphan_file -d root test.img \
  || { echo "mkfs failed (try removing ^orphan_file)"; exit 1; }

adb wait-for-device; adb root >/dev/null; sleep 2; adb wait-for-device
adb shell 'rm -f /mnt/nandj/t.bin'
adb push test.img /mnt/nandj/test.img

echo "== applets present? =="
adb shell "for a in chroot losetup mount umount gunzip tar mke2fs mkfs.ext4 e2fsck; do $BB --list | $BB grep -x \$a >/dev/null && echo have \$a || echo MISSING \$a; done"

echo "== loop mount =="
adb shell "mkdir -p /mnt/dbtest; $BB umount /mnt/dbtest 2>/dev/null; $BB losetup -d /dev/block/loop0 2>/dev/null
$BB losetup /dev/block/loop0 /mnt/nandj/test.img && $BB mount -t ext4 /dev/block/loop0 /mnt/dbtest; echo mount_exit=\$?
dmesg | tail -5; ls -l /mnt/dbtest /mnt/dbtest/bin | head"

echo "== chroot =="
adb shell "$BB mount -o bind /proc /mnt/dbtest/proc; $BB mount -o bind /dev /mnt/dbtest/dev; $BB mount -o bind /sys /mnt/dbtest/sys
$BB chroot /mnt/dbtest /bin/busybox sh -c 'echo CHROOT_OK; uname -r; ls /proc | head -3'"

echo "== cleanup =="
adb shell "$BB umount /mnt/dbtest/sys /mnt/dbtest/dev /mnt/dbtest/proc /mnt/dbtest; $BB losetup -d /dev/block/loop0; rm -f /mnt/nandj/test.img; sync"
EOF
chmod +x cmx_chroot_test.sh
bash -x ./cmx_chroot_test.sh 2>&1 | tee

#!/usr/bin/env bash
set -e

BB=/system/bin/busybox
G="$HOME/Downloads/cmx_debian/debian2g.img.gz"
PARTDIR=/mnt/nandj/debian_parts
DEST=/mnt/nandj
MD5=b194e497f9be5886574a237da3224840
EXPECTED=2147483648

adb wait-for-device

echo "Checking local archive..."
gzip -t "$G"

PARTS=( "$HOME"/Downloads/cmx_debian/debian.part.* )
TOTAL=${#PARTS[@]}
if [ "$TOTAL" -eq 0 ] || [ ! -f "${PARTS[0]}" ]; then
    echo "No chunks found. Create them first with:"
    echo "split -b 20M -d -a 3 debian2g.img.gz debian.part."
    exit 1
fi

echo "Found $TOTAL chunks."

echo "Mounting NAND..."
adb shell "mkdir -p /mnt/nandj"
adb shell "$BB mount | $BB grep -q ' /mnt/nandj ' || $BB mount -t vfat /dev/block/nandj /mnt/nandj"

if [ "$(adb shell "$BB mount" | grep -c ' /mnt/nandj ')" -eq 0 ]; then
    echo "nandj NOT mounted. Aborting."
    exit 1
fi

if adb shell "$BB mount" | grep -q debian; then
    echo "Debian is mounted. Reboot first."
    exit 1
fi

echo "Creating chunk directory..."
adb shell "mkdir -p $PARTDIR"

echo "Uploading $TOTAL chunks..."
i=0
for FILE in "${PARTS[@]}"; do
    NAME=$(basename "$FILE")
    i=$((i+1))
    echo "[$i/$TOTAL] $NAME"
    adb push "$FILE" "$PARTDIR/$NAME"

    LOCAL=$(wc -c < "$FILE" | tr -d ' ')
    REMOTE=$(adb shell "$BB wc -c < $PARTDIR/$NAME" | tr -d '\r ')

    if [ "$LOCAL" != "$REMOTE" ]; then
        echo "Size mismatch: $NAME. Aborting."
        exit 1
    fi
    echo "Verified $NAME"
done

echo "Reassembling archive..."
adb shell "$BB cat $PARTDIR/debian.part.* > $DEST/debian_new.img.gz && sync"

echo "Checking archive MD5..."
REMOTE_MD5=$(adb shell "$BB md5sum $DEST/debian_new.img.gz" | cut -d ' ' -f1 | tr -d '\r')
echo "Remote MD5: $REMOTE_MD5"

if [ "$REMOTE_MD5" != "$MD5" ]; then
    echo "MD5 mismatch. Original image untouched."
    exit 1
fi

echo "Archive verified. Extracting..."
adb shell "$BB gunzip -c $DEST/debian_new.img.gz > $DEST/debian_new.img && sync"

SZ=$(adb shell "$BB wc -c < $DEST/debian_new.img" | tr -d '\r ')
echo "Extracted size: $SZ"

if [ "$SZ" != "$EXPECTED" ]; then
    echo "Wrong image size. Original image untouched."
    exit 1
fi

echo "Replacing original image..."
adb shell "$BB mv $DEST/debian.img $DEST/debian.img.old && $BB mv $DEST/debian_new.img $DEST/debian.img && sync"

echo "New image installed. Old image preserved as debian.img.old."
echo "Uploading layerfix..."
adb push "$HOME/Downloads/layerfix" /data/local/tmp/layerfix
adb shell "chmod 755 /data/local/tmp/layerfix"

echo "SUCCESS!"

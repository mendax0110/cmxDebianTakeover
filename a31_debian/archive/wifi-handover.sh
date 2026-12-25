#!/system/bin/sh

B=/system/bin/busybox
D=/mnt/debian
LOG=/data/local/tmp/wifi-handover.log

exec >>"$LOG" 2>&1

echo
echo "=== Debian Wi-Fi handover: $(date) ==="

# The Debian filesystem must already be mounted.
if ! grep -q " $D " /proc/mounts; then
    echo "ERROR: Debian filesystem is not mounted."
    exit 1
fi

# Stop Android's Wi-Fi supplicant.
echo "Stopping Android P2P supplicant..."
stop p2p_supplicant 2>/dev/null

i=0
while [ "$i" -lt 30 ]; do
    STATE=$(getprop init.svc.p2p_supplicant)
    ANDROID_PROC=$(ps | grep '/system/bin/wpa_supplicant' | grep -v grep)

    if [ "$STATE" = "stopped" ] && [ -z "$ANDROID_PROC" ]; then
        break
    fi

    sleep 1
    i=$((i + 1))
done

if [ "$STATE" != "stopped" ] || [ -n "$ANDROID_PROC" ]; then
    echo "ERROR: Android supplicant did not stop."
    echo "$ANDROID_PROC"
    exit 1
fi

echo "Android supplicant stopped."

# Start Debian's supplicant only if it isn't already running.
DEBIAN_PROC=$(ps | grep '/usr/sbin/wpa_supplicant' | grep -v grep)

if [ -z "$DEBIAN_PROC" ]; then
    echo "Starting Debian wpa_supplicant..."
    rm -f "$D/tmp/wpa-handover.log"

    $B chroot "$D" /usr/sbin/wpa_supplicant \
        -B -D nl80211 -i wlan0 \
        -c /etc/wpa_supplicant/wpa_supplicant.conf \
        -f /tmp/wpa-handover.log || {
            echo "ERROR: Could not start Debian wpa_supplicant."
            exit 1
        }
else
    echo "Debian wpa_supplicant is already running."
fi

# Wait for a real connection event.
i=0
CONNECTED=0

while [ "$i" -lt 45 ]; do
    if grep -q 'CTRL-EVENT-CONNECTED' "$D/tmp/wpa-handover.log" 2>/dev/null; then
        CONNECTED=1
        break
    fi

    sleep 2
    i=$((i + 1))
done

if [ "$CONNECTED" -ne 1 ]; then
    echo "ERROR: Debian Wi-Fi did not connect."
    tail -40 "$D/tmp/wpa-handover.log"
    exit 1
fi

echo "Debian Wi-Fi connected."

# Start DHCP only if no IPv4 address is assigned.
if ! ip -4 addr show wlan0 | grep -q 'inet '; then
    DHCP_PROC=$(ps | grep '/usr/sbin/dhclient' | grep -v grep)

    if [ -z "$DHCP_PROC" ]; then
        echo "Starting DHCP client..."
        $B chroot "$D" /usr/sbin/dhclient -1 -v wlan0 || {
            echo "ERROR: DHCP client failed."
            exit 1
        }
    else
        echo "DHCP client already running; waiting for its lease."
    fi
fi

i=0
while [ "$i" -lt 30 ]; do
    if ip -4 addr show wlan0 | grep -q 'inet '; then
        break
    fi
    sleep 2
    i=$((i + 1))
done

if ! ip -4 addr show wlan0 | grep -q 'inet '; then
    echo "ERROR: No IPv4 address obtained."
    exit 1
fi

echo "Wi-Fi IPv4 address:"
ip -4 addr show wlan0

# Start Dropbear only if it isn't already running.
DROPBEAR_PROC=$(ps | grep '/usr/sbin/dropbear' | grep -v grep)

if [ -z "$DROPBEAR_PROC" ]; then
    echo "Starting Dropbear SSH..."
    $B chroot "$D" /usr/sbin/dropbear -s -w -p 22 || {
        echo "ERROR: Dropbear failed to start."
        exit 1
    }
else
    echo "Dropbear is already running."
fi

echo "=== Wi-Fi handover and SSH startup completed ==="
exit 0

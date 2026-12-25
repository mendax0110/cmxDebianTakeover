#!/system/bin/sh

# NOTE AdrGos: This file needs to be in /system/bin/preinstall.sh 
echo 0 > /proc/sys/kernel/sysrq
for f in /proc/sys/net/ipv4/conf/*/accept_redirects; do [ -w "$f" ] && echo 0 > "$f"; done
for f in /proc/sys/net/ipv4/conf/*/send_redirects; do [ -w "$f" ] && echo 0 > "$f"; done
for f in /proc/sys/net/ipv4/conf/*/rp_filter; do [ -w "$f" ] && echo 2 > "$f"; done

# Start Debian desktop independently of Wi-Fi and SSH.
(
    /system/bin/sh /system/bin/debian-boot
) </dev/null >/dev/null 2>&1 &

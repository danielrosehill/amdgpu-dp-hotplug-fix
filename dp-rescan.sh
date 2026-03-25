#!/bin/bash
# Force AMDGPU to re-scan DisplayPort connections after boot
# Workaround for missed HPD signals on Navi 32
#
# The amdgpu driver can miss DisplayPort hotplug signals during early boot
# if the monitor isn't ready fast enough for the AUX channel handshake.
# This script forces a re-detect after the graphical target is up.

CONNECTOR="card1-DP-2"
SYSFS_STATUS="/sys/class/drm/${CONNECTOR}/status"
HPD_DISABLE="/sys/kernel/debug/dri/1/amdgpu_dm_disable_hpd"

# Wait for monitors to fully power on
sleep 5

if [ ! -f "$SYSFS_STATUS" ]; then
    logger -t dp-rescan "Connector ${CONNECTOR} not found, exiting"
    exit 1
fi

STATUS=$(cat "$SYSFS_STATUS")

if [ "$STATUS" = "disconnected" ]; then
    logger -t dp-rescan "${CONNECTOR} disconnected at boot, forcing re-detect"

    # Attempt 1: soft re-detect via sysfs
    echo "detect" > "$SYSFS_STATUS" 2>/dev/null
    sleep 2

    STATUS=$(cat "$SYSFS_STATUS")
    if [ "$STATUS" = "connected" ]; then
        logger -t dp-rescan "${CONNECTOR} detected after soft re-scan"
        exit 0
    fi

    # Attempt 2: toggle HPD on the display controller
    logger -t dp-rescan "Soft re-scan failed, toggling HPD"
    echo 0 > "$HPD_DISABLE" 2>/dev/null
    sleep 1
    echo 1 > "$HPD_DISABLE" 2>/dev/null
    sleep 1
    echo 0 > "$HPD_DISABLE" 2>/dev/null
    sleep 2

    STATUS=$(cat "$SYSFS_STATUS")
    logger -t dp-rescan "After HPD toggle, ${CONNECTOR} status: ${STATUS}"
else
    logger -t dp-rescan "${CONNECTOR} connected normally, no action needed"
fi

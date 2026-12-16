#!/bin/bash
set -o pipefail

#loop through rtc devices to find "rv3028"
rtc_dev=""
for sys_path in /sys/class/rtc/rtc*
do 
    file_name="${sys_path}/name"
    if [ -r "$file_name" ] && grep -q "rv3028" "$file_name"; then
        rtc_dev=$(basename "$sys_path")
        echo "RTC-RV3028 registered as ${rtc_dev}..."
        break
    fi
done

if [ -z "$rtc_dev" ]; then
    echo "RTC-RV3028 device not found..."
    exit 1
fi
#########################################################################
#########################################################################
#backup switching mode (bsm) and level switching mode (lsm) defined linux rtc header; see "linux/include/uapi/linux/rtc.h"
bsm=0x2
lsm=0x2

current_mode=$(hwclock --rtc=/dev/"$rtc_dev" --param-get="$bsm" | grep -oE '0x[0-9a-fA-F]+' | tail -n1)

if [ -z "$current_mode" ]; then
    echo "RTC-RV3028: could not read device mode..."
    #exit 1
else
    if [ "$((current_mode))" -eq "$((lsm))" ]; then
        echo "RTC-RV3028 Level Switching Mode (LSM) Active..."
    elif hwclock --rtc=/dev/"$rtc_dev" --param-set="$bsm=$lsm"; then
        echo "RTC-RV3028 Level Switching Mode (LSM) Enabled..."
    else
        echo "RTC-RV3028: Could Not Enable Level Switching Mode (LSM)..."
    fi
fi

#########################################################################
#########################################################################
#The following is used to either set times for 1 of 2 cases:
#   1. rv3028 time is persisted through satellite shutdown/reboot
#       - set system time from rv3028; then set all other clocks from system time
#       - Time should still be checked after to validate time is current
#   2. rv3028 is invalid (see power on reset flag - PORF)
#       - sync all clocks from system time
#       - GPS will be required to update time
rtc_clock=$(hwclock --rtc=/dev/"$rtc_dev" --show --utc --noadjfile)
#check if extracted string exists
if [ -n "$rtc_clock" ]; then
    echo "RTC-RV3028 time valid ("$rtc_clock"), setting system time..."
    hwclock --rtc=/dev/"$rtc_dev" --hctosys --utc --noadjfile
    skip_dev="$rtc_dev"
else
    echo "RTC-RV3028 time invalid (PORF / power loss)..."
    echo "GPS required to update/sync clocks..."
    skip_dev=""
fi

#system time -> every other RTC
for sys_path in /sys/class/rtc/rtc*
do
    dev=$(basename "$sys_path")
    if [ "$dev" != "$skip_dev" ]; then
        echo "Syncing "$dev" to system time..."
        hwclock --rtc=/dev/"$dev" --systohc --utc --noadjfile
    fi
done

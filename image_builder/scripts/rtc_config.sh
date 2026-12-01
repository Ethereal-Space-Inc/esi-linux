#!/bin/bash
set -o pipefail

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
bsm=0x2
lsm=0x2

current_mode=$(hwclock --rtc=/dev/"$rtc_dev" --param-get="$bsm" | grep -oE '0x[0-9a-fA-F]+' | tail -n1)

if [ -z "$current_mode" ]; then
    echo "RTC-RV3028: could not read device mode..."
    exit 1
else
    if [ "$((current_mode))" -eq "$((lsm))" ]; then
        echo "RTC-RV3028 Level Switching Mode (LSM) Active..."
    else
        echo "RTC-RV3028 Level Switching Mode (LSM) Enabled..."
        hwclock --rtc=/dev/"$rtc_dev" --param-set=$bsm=$lsm
    fi
fi

#########################################################################
#########################################################################

rtc_clock=$(hwclock --rtc=/dev/"$rtc_dev" --show --utc)
#check if extracted string exists
if [ -z "$rtc_clock" ]; then
    echo "RTC-RV3028 time invalid (PORF / power loss)..."
    echo "Syncing RTC-RV3028 from system clock..."
    hwclock --rtc=/dev/"$rtc_dev" --systohc --utc
    echo "RTC-RV3028 set from system clock; GPS required to update/sync clocks..."
    exit 0
fi

#get date/time from main clock
rtc_date=$(date -d "$rtc_clock")
sys_date=$(date)
if [ "$rtc_date" == "$sys_date" ]; then
    if [ $(("$rtc_date" +%Y)) -eq 2000 ]; then
    echo "Clock times are invalid; GPS required to update/sync clocks..."
    fi
else
    echo "Clocks out of sync; GPS required to update/sync clocks..."
fi

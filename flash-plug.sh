#!/bin/bash
# Flash an Athom Plug V5 (ESP32-C5) with ESPHome + native HomeKit over Wi-Fi.
# Usage: ./flash-plug.sh <plug-ip> [homekit-code XXX-XX-XXX]
# Without a code, a random valid one is generated. Write it down: you need it to pair.
set -e
cd "$(dirname "$0")"
IP="$1"; CODE="$2"
[ -z "$IP" ] && { echo "usage: $0 <plug-ip> [XXX-XX-XXX]"; exit 1; }
if [ -z "$CODE" ]; then
  while :; do
    D=$(printf "%08d" $(( (RANDOM * 32768 + RANDOM) % 100000000 )))
    # HomeKit rejects all-same-digit codes and 12345678 / 87654321
    [[ "$D" =~ ^(.)\1{7}$ || "$D" == 12345678 || "$D" == 87654321 ]] || break
  done
  CODE="${D:0:3}-${D:3:2}-${D:5:3}"
fi
[[ "$CODE" =~ ^[0-9]{3}-[0-9]{2}-[0-9]{3}$ ]] || { echo "code must look like 123-45-678"; exit 1; }
ESPHOME="${ESPHOME:-.venv/bin/esphome}"
[ -x "$ESPHOME" ] || { echo "run: python3 -m venv .venv && .venv/bin/pip install -r requirements.txt"; exit 1; }
./apply-patches.sh >/dev/null
"$ESPHOME" -s homekit_setup_code "$CODE" compile athom-plug-v5-homekit.yaml
"$ESPHOME" -s homekit_setup_code "$CODE" upload athom-plug-v5-homekit.yaml --device "$IP"
echo
echo "Flashed $IP. HomeKit pairing code: $CODE"
echo "$(date '+%F %T')  $IP  $CODE" >> pairing-codes.local.txt

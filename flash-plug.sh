#!/bin/bash
# Flash an Athom Plug V5 (ESP32-C5) with ESPHome + native HomeKit over Wi-Fi.
# Usage: ./flash-plug.sh <plug-ip> [homekit-code]
#   The code is 8 digits, in any grouping: 1234-5678 (as the Home app shows it),
#   123-45-678 (HomeKit's internal format) or 12345678.
#   Without a code, a random valid one is generated. Write it down: you need it to pair.
set -e
cd "$(dirname "$0")"
IP="$1"; INPUT="$2"
[ -z "$IP" ] && { echo "usage: $0 <plug-ip> [1234-5678]"; exit 1; }
if [ -n "$INPUT" ]; then
  D="${INPUT//[^0-9]/}"
  [ ${#D} -eq 8 ] || { echo "the HomeKit code must have exactly 8 digits (e.g. 4821-9736)"; exit 1; }
else
  D=""
fi
invalid() { [[ "$1" =~ ^(.)\1{7}$ || "$1" == 12345678 || "$1" == 87654321 ]]; }
if [ -z "$D" ]; then
  while :; do
    D=$(printf "%08d" $(( (RANDOM * 32768 + RANDOM) % 100000000 )))
    invalid "$D" || break
  done
fi
invalid "$D" && { echo "HomeKit rejects that code (all same digit, 12345678 or 87654321). Pick another."; exit 1; }
CODE="${D:0:3}-${D:3:2}-${D:5:3}"     # format the firmware needs
HOME_CODE="${D:0:4}-${D:4:4}"         # format the Home app shows
if [ -n "$CODE_ONLY" ]; then echo "$HOME_CODE $CODE"; exit 0; fi
ESPHOME="${ESPHOME:-.venv/bin/esphome}"
[ -x "$ESPHOME" ] || { echo "run: python3 -m venv .venv && .venv/bin/pip install -r requirements.txt"; exit 1; }
./apply-patches.sh >/dev/null
"$ESPHOME" -s homekit_setup_code "$CODE" compile athom-plug-v5-homekit.yaml
"$ESPHOME" -s homekit_setup_code "$CODE" upload athom-plug-v5-homekit.yaml --device "$IP"
echo
echo "Flashed $IP."
echo "HomeKit pairing code: $HOME_CODE   (same 8 digits as $CODE)"
echo "$(date '+%F %T')  $IP  $HOME_CODE  ($CODE)" >> pairing-codes.local.txt

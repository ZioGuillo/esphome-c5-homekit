#!/bin/bash
# Patches HAP-ESPHome's downloaded IDF components for ESP32-C5 + ESP-IDF 6.1 / GCC 15.
# Patches the local esp-homekit-sdk checkout once; homekit_base uses it by path.
set -e
B="${1:-$(cd "$(dirname "$0")" && pwd)/esp-homekit-sdk/components/homekit}"
# 1) ESP32-C5 missing from chip list
F="$B/esp_hap_platform/src/esp_mfi_i2c.c"
grep -q ESP32C5 "$F" || perl -0pi -e 's|#else\n#error "please include ets_sys.h"|#elif CONFIG_IDF_TARGET_ESP32C5\n#include "esp32c5/rom/ets_sys.h"\n#else\n#error "please include ets_sys.h"|' "$F"
# 2) GCC 15 / C23: unused param conflicts with K&R-style prototype
perl -pi -e 's/^int hap_get_next_aid\(char \*id\)/int hap_get_next_aid(void)/' "$B/esp_hap_core/src/esp_hap_database.c"
echo "patches applied"
# 3) ESP-IDF 6 removed ESP_IF_WIFI_* aliases
grep -rlE "ESP_IF_WIFI_(STA|AP)" "$B"/esp_hap_* 2>/dev/null | xargs -r perl -pi -e 's/\bESP_IF_WIFI_STA\b/WIFI_IF_STA/g; s/\bESP_IF_WIFI_AP\b/WIFI_IF_AP/g'
echo "idf6 wifi patch applied"
# 4) mbedTLS 4 (IDF 6): legacy hash/AES APIs moved to private headers behind MBEDTLS_DECLARE_PRIVATE_IDENTIFIERS
for f in $(grep -rlE '#include [<"]mbedtls/(aes|sha1|sha256|sha512)\.h' "$B"/esp_hap_* "$B"/mu_srp "$B"/hkdf-sha 2>/dev/null); do
  grep -q MBEDTLS_DECLARE_PRIVATE_IDENTIFIERS "$f" || perl -0pi -e 's|^|#ifndef MBEDTLS_DECLARE_PRIVATE_IDENTIFIERS\n#define MBEDTLS_DECLARE_PRIVATE_IDENTIFIERS\n#endif\n|' "$f"
  perl -pi -e 's{#include ([<"])mbedtls/(aes|sha1|sha256|sha512)\.h([>"])}{#include $1mbedtls/private/$2.h$3}' "$f"
done
echo "mbedtls4 patch applied"
# 5) IDF 6 on C5 exposes SHA-512 only through PSA: rewrite esp_mfi_sha512_* wrappers
python3 "$(dirname "$0")/patches/sha512_psa.py" "$B/esp_hap_platform/src/esp_mfi_sha.c"
# 6) ESPHome owns Wi-Fi; HAP starts before STA config exists and would advertise sf=2 ("unconfigured") forever
perl -0pi -e 's/(bool hap_is_network_configured\(void\)\n\{\n)(?!    return true;)/$1    return true; \/* ESPHome manages Wi-Fi *\/\n/' "$B/esp_hap_core/src/esp_hap_wifi.c"
echo "network-configured patch applied"

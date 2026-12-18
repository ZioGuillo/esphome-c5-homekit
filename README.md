# ESPHome + native Apple HomeKit on ESP32-C5 (Athom Plug V5 / IoTorero PG03V5)

Firmware for the **Athom Plug V5** (ESP32-C5, BL0942 power metering) that keeps all of
Athom's stock ESPHome features and adds **native HomeKit**: the plug pairs straight into the
Apple Home app. No Home Assistant or Homebridge is needed.

<p align="center">
  <img src="docs/images/box.jpg" width="200" alt="IoTorero Smart Wi-Fi Plug box, made for ESPHome">
  &nbsp;
  <img src="docs/images/front.jpg" width="200" alt="Front of the plug: US outlet, touch button and status LED">
  &nbsp;
  <img src="docs/images/back.jpg" width="200" alt="Back label: model PG03V5, ESP32-C5, FCC ID 2A7ZI-PG03">
</p>
<p align="center"><sub>Retail box &nbsp;·&nbsp; Front: outlet, button, status LED &nbsp;·&nbsp; Back label: model PG03V5, ESP32-C5</sub></p>

> **Hardware:** sold as the **IoTorero Smart Wi-Fi Plug** (model **PG03V5**, FCC ID 2A7ZI-PG03, US, 16 A)
> and as the **Athom Plug V5**. Same ESP32-C5 board, and both ship with Athom's ESPHome firmware.

Built on [HAP-ESPHome](https://github.com/rednblkx/HAP-ESPHome) and rednblkx's
[esp-homekit-sdk](https://github.com/rednblkx/esp-homekit-sdk) fork. Neither supports the
ESP32-C5 or ESP-IDF 6 upstream, so both are vendored here with patches (see below).

Tested 2026-12-17: ESPHome 2026.12.1, ESP-IDF 6.1.1, IoTorero PG03V5 (US), iOS Home app.

## What you get

| Feature | Behavior |
|---|---|
| HomeKit | The relay appears as a switch in Apple Home. Pairing survives reboots and OTA updates. |
| Blue LED | Mirrors the relay: on means the outlet is on. It no longer blinks for "no Home Assistant". |
| Power-on state | Defaults to **Restore previous state**. You can change it on the web page. |
| Button | Short press toggles the outlet. Holding it 4 s does a factory reset. |
| Web page | `http://<plug-ip>/` shows voltage, current, power, energy and settings, and has an OTA upload. |
| Home Assistant | The native API is still enabled, so you can add the plug to HA later if you want. |
| No reboot loop | `api: reboot_timeout: 0s`, so the plug doesn't restart (and flick the relay) every 15 min when no Home Assistant is connected. |
| Wi-Fi | `power_save_mode: none`: the plug is mains powered, so the radio stays awake and HomeKit responds immediately. |
| Removed | Athom's cloud "Firmware Update" (it would overwrite HomeKit) and Improv BLE onboarding (to save space). |

## Setup (once per Mac)

```bash
git clone git@github.com:ZioGuillo/esphome-c5-homekit.git
cd esphome-c5-homekit
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
```

The first build downloads ESP-IDF 6.1.1, which takes several minutes. Later builds take about a minute.

## Flash a new plug

1. Plug it in and connect it to Wi-Fi with Athom's stock setup: join the `athom-smart-plug-v5-xxxxxx`
   hotspot and enter your Wi-Fi details.
2. Find its IP address in the Firewalla app, or run `dns-sd -B _esphomelib._tcp`.
3. Flash it:

```bash
./flash-plug.sh 192.168.1.88              # generates a random HomeKit code and prints it
./flash-plug.sh 192.168.1.88 4821-9736    # or choose the 8-digit code yourself
```

The script prints the pairing code and logs it to `pairing-codes.local.txt`, which git ignores.

4. Pair it: **Home app → + → Add Accessory → More options… → "Athom Plug V5" → enter the code →
   Add Anyway**.

**About the code format:** a HomeKit code is 8 digits. The Home app shows it as `XXXX-XXXX`
(e.g. `4821-9736`), while the firmware stores the same digits as `XXX-XX-XXX` (`482-19-736`).
`flash-plug.sh` accepts either form, or just the 8 digits, and prints both.

The plug keeps its Wi-Fi settings through the flash, because neither firmware hardcodes a network.
Use a **different code for each plug**. HomeKit refuses codes with all the same digit (`0000-0000` … `9999-9999`), `1234-5678`
and `8765-4321`.

### Updating a plug already running this firmware

Rerun `./flash-plug.sh <ip> <its existing code>`, in either format. The plug stays paired.

## Files

| Path | What |
|---|---|
| `athom-plug-v5-homekit.yaml` | Athom's official `athom-smart-plug-v5.yaml` (v5.0.10), with HomeKit added and the changes listed above. |
| `flash-plug.sh` | Builds the firmware with a per-plug pairing code, then OTA-flashes it. |
| `apply-patches.sh`, `patches/` | Patch the vendored SDK for C5 and IDF 6. Idempotent; `flash-plug.sh` runs it. |
| `HAP-ESPHome/components/` | Vendored HAP-ESPHome. `homekit_base/__init__.py` points at the local SDK instead of git. |
| `esp-homekit-sdk/components/homekit/` | Vendored esp-homekit-sdk (`esphome` branch), already patched. |

## Patches (why this repo exists)

| # | Problem | Fix |
|---|---|---|
| 1 | `esp_mfi_i2c.c` has no ESP32-C5 entry and stops with `#error "please include ets_sys.h"` | Add the C5 branch. |
| 2 | GCC 15 defaults to C23, so `int f();` conflicts with `int f(char *id)` | `hap_get_next_aid(void)`. |
| 3 | IDF 6 removed `ESP_IF_WIFI_STA/AP` | Use `WIFI_IF_STA/AP`. |
| 4 | mbedTLS 4 moved `aes.h`/`sha*.h` to private headers | `MBEDTLS_DECLARE_PRIVATE_IDENTIFIERS` plus `mbedtls/private/*.h`. |
| 5 | Legacy `mbedtls_sha512_*` is not built on IDF 6 for the C5 | Rewrite the SHA-512 wrapper on the PSA Crypto API. |
| 6 | HAP starts before ESPHome brings Wi-Fi up, so it advertised `sf=2` ("unconfigured") forever | `hap_is_network_configured()` returns true, since ESPHome owns Wi-Fi. |
| yaml | ESPHome 2026.10+ trims mbedTLS, which breaks the ECDHE-RSA prerequisite check and removes SHA-512 | `CONFIG_MBEDTLS_RSA_C`, `PKCS1_V15` and `SHA512_C` in `sdkconfig_options`. |

The build stays on **ESP-IDF 6.1.1**, the version Athom's stock firmware uses, so the app matches
the bootloader already on the plug. App rollback is enabled: if an image fails to boot, the plug
returns to the previous one.

## Caveats

- **OTA has no password**, just like Athom's stock firmware. To add one, set `password:` under
  `ota: - platform: esphome`. After that, every later flash needs it.
- **Don't** flash Athom's own firmware from the web page unless you want to drop HomeKit.
- To go back to stock, upload Athom's `athom-smart-plug-v5` firmware on the web page's OTA upload.
  It's on <https://athom-tech.github.io/esp32-configs/>.
- Upgrading ESPHome or the IDF version can bring new build breaks. Pin `requirements.txt` and test
  on one plug first.
- **Relay flicks off/on every ~15 min?** That's ESPHome's default `api: reboot_timeout` restarting a
  plug that no Home Assistant connects to. This repo sets it to `0s`. Plugs flashed before that
  fix: rerun `./flash-plug.sh <ip> <code>`.
- The Home app can't show power or energy for outlets. Use the web page or Home Assistant for that.

## Licenses

This repo is released under **GPL-3.0** (`LICENSE`), since it includes and modifies GPL-3.0 code.
HAP-ESPHome is GPL-3.0 (`HAP-ESPHome/components/homekit_base/LICENSE`). esp-homekit-sdk is
Espressif's SDK as forked by rednblkx; see `esp-homekit-sdk/README.upstream.md`. The plug YAML
comes from [athom-tech/esp32-configs](https://github.com/athom-tech/esp32-configs). Espressif's open HomeKit SDK is for
non-commercial use; commercial HomeKit products need Apple's MFi program and Espressif's MFi SDK.
This is a personal hobby project, not affiliated with Athom, Espressif or Apple.

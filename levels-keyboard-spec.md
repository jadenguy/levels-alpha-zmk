# Levels: build specification for a wireless split ZMK keyboard

This document is self-contained. It describes the hardware, wiring and complete firmware configuration of the "Levels" keyboard, so you can build a compatible one without access to the original repository.

To reproduce the firmware, create the files in [section 6](#6-firmware-files) exactly as given, then follow [section 7](#7-build). Sections 2 to 5 explain the hardware and the reasons behind the configuration. Read them before changing anything.

## 1. Overview

Levels is a 54-key, column-staggered split keyboard with a trackball in each half. It has three wireless devices:

| Device | Controller | Split role | Function |
|---|---|---|---|
| Left half | nice!nano v2 (nRF52840) | Peripheral | 27 keys, trackball used for scrolling |
| Right half | nice!nano v2 (nRF52840) | Peripheral | 27 keys, trackball used for the pointer |
| Dongle | Seeed Studio XIAO nRF52840 (XIAO BLE) | Central | Runs the keymap, drives a status screen, connects to the computer by USB or Bluetooth |

The halves talk only to the dongle, over Bluetooth LE. They cannot act as a keyboard without it, and plugging a half into USB only charges it or lets you flash it.

## 2. Compatibility requirements

For a new half or dongle to work with an existing Levels set, keep all of these the same:

- **ZMK version.** Build all three devices from the same ZMK commit. The commit is pinned in `config/west.yml`.
- **Matrix transform.** Five rows by 12 columns. The left half reports columns 0-5 and the right half reports 6-11, through `col-offset = <6>`. This produces the key positions in section 4.
- **Trackball channel numbers.** `zmk,input-split` channel `reg = <0>` is the right (pointer) ball, and `reg = <1>` is the left (scroll) ball. The halves and the dongle must agree.
- **Split roles.** The dongle is the only central and accepts two peripherals.

The keymap runs only on the dongle. You can change it, the pointer speed or the scroll speed by reflashing the dongle alone. Sensor CPI is set on each half.

Pins may differ on new hardware, as long as each switch still reports the same row and column.

## 3. Hardware

### Parts

- 2 × nice!nano v2, or an nRF52840 board with the same pinout and a switched VCC rail
- 1 × Seeed Studio XIAO nRF52840
- 54 × key switches, each with a diode
- 2 × PixArt PMW3610 sensor modules, with lenses and balls
- 1 × ST7789V SPI display, 240 × 280 pixels, with a backlight that can be PWM-controlled
- 2 × single-cell LiPo batteries suitable for the nice!nano

The configuration does not specify the switch type, diode part, battery capacity, ball diameter or case. Choose these yourself or ask the keyboard's owner. Case files exist but are not included here.

### Key matrix wiring

Pin numbers are Pro Micro labels, as used by `&pro_micro` in the firmware. The nRF pin is in parentheses.

Rows are the same on both halves:

| Row | Pin |
|---|---|
| 0 (top) | 21 (P0.31) |
| 1 | 18 (P1.15) |
| 2 (home) | 8 (P1.04) |
| 3 | 7 (P0.11) |
| 4 (thumb) | 6 (P1.00) |

Columns are numbered left to right across the whole keyboard:

| Pin | Left half column | Right half column |
|---|---|---|
| 16 (P0.10) | 0 (outer) | 11 (outer) |
| 20 (P0.29) | 1 | 10 |
| 19 (P0.02) | 2 | 9 |
| 10 (P0.09) | 3 | 8 |
| 9 (P1.06) | 4 | 7 |
| 15 (P1.13) | 5 (inner) | 6 (inner) |

The two halves are mirror images: the same pin serves the same finger column on each. The thumb row uses only columns 3-5 on the left and 6-8 on the right.

**Diode direction is column to row** (`col2row`). Current flows from the column pin to the row pin, so the cathode (the banded end) faces the row. Rows are inputs with internal pull-downs, and columns are driven high.

### Trackball wiring (same on both halves)

| PMW3610 signal | nRF pin | Pro Micro label |
|---|---|---|
| SCLK | P0.20 | 3 |
| SDIO (one bidirectional data line) | P0.17 | 2 |
| NCS | P0.22 | 4 |
| MOTION (active low) | P0.24 | 5 |
| VCC | Switched VCC rail | VCC |
| GND | GND | GND |

- The sensor has a single data line, so SPI MOSI and MISO are deliberately mapped to the same pin.
- Check your module's supply voltage. The nice!nano VCC rail is 3.3 V, and a bare PMW3610 needs a lower supply, so use a module with its own regulator.
- No reset pin is connected.

### Dongle display wiring

These pins come from the `dongle_screen` module, not from the files below.

| Display signal | XIAO pin | nRF pin |
|---|---|---|
| SCK | D8 | P1.13 |
| MOSI / SDA | D10 | P1.15 |
| CS | D9 | P1.14 |
| DC | D7 | P1.12 |
| RST | D3 | P0.29 |
| Backlight (PWM) | D6 | P1.11 |

The module also supports an APDS9960 ambient light sensor on I2C, with its interrupt on D2. This build does not use one.

To build a dongle without a display, remove `dongle_screen` from the dongle's `shield` value and the `CONFIG_DONGLE_SCREEN_*` lines from `levels_dongle.conf`.

## 4. Key positions

Combos and hold-tap settings refer to keys by these numbers.

```
 0  1  2  3  4  5      6  7  8  9 10 11
12 13 14 15 16 17     18 19 20 21 22 23
24 25 26 27 28 29     30 31 32 33 34 35
36 37 38 39 40 41     42 43 44 45 46 47
         48 49 50     51 52 53
```

The physical layout in the firmware is a plain grid, which only affects how ZMK Studio draws the keyboard. If you are designing a case or PCB, the original's vertical column offsets, in key units and from outer to inner column, are 0.375, 0.375, 0.125, 0, 0.125 and 0.25, where larger numbers sit lower. The thumb keys are rotated by roughly 0, 15 and 30 degrees, increasing towards the centre.

## 5. Behaviour

### Layers

| # | Layer | How to reach it from the base layer |
|---|---|---|
| 0 | Base (Colemak-DH) | Default |
| 1 | Navigation | Hold Space |
| 2 | Mouse, plus slower pointer | Hold Tab |
| 3 | Media | Hold Escape |
| 4 | Numbers | Hold Enter |
| 5 | Symbols | Hold Backspace |
| 6 | Function keys | Hold Delete |
| 7 | Numpad | Hold position 36 or 47, or toggle with a combo |
| 8 | Bluetooth and output | Hold position 12, 24 or 35 |
| 9 | Game+ (QWERTY left half, no hold-taps, with arrows, mouse buttons and volume on the right) | Toggle with a combo |
| 10 | Game (Game+ with a full QWERTY right half) | From Game+, toggle with a combo |

The home row holds GUI, Alt, Ctrl and Shift from the outer finger inwards, mirrored on the right. The `hml` and `hmr` behaviours mostly require a key on the opposite half before a hold counts, which prevents accidental modifiers.

### Combos

| Positions | Action |
|---|---|
| 0 + 1 to 0 + 5 | Switch to Bluetooth and select profile 1 to 5 |
| 0 + 11 | Unlock ZMK Studio (Studio build only) |
| 0 + 12 | Switch output to USB |
| 0 + 36 | Clear all Bluetooth profiles |
| 18 + 19 | Left click |
| 19 + 20 | Right click |
| 24 + 36, or 35 + 47 | Toggle the numpad layer |
| 23 + 35 | Toggle Game+, or return to base from Game |
| 11 + 23 | Toggle between Game+ and Game (only from those layers) |
| 41 + 42 | Put the dongle into its bootloader |

Combos that use left-hand keys are disabled on the game layers, so they cannot delay those keys or fire by accident. The right click combo is also disabled on Game+, where it would delay the up arrow. When adding a layer, add its number to their `layers` lists if you want these combos there.

### Trackballs

| | Right ball | Left ball |
|---|---|---|
| Function | Pointer | Scroll, snapped to vertical or horizontal |
| Sensor resolution | 2400 CPI | 600 CPI |
| Base scaling | 1/4 | 1/10 |
| With layer 2 held | A further 1/4, so 1/16 overall | A further 1/4, so 1/40 overall |

Layer overrides (`slowMouse` and `slowScroll`) run before the base `input-processors` list, and `process-next` then runs the base list too, so the two scales multiply. The left ball's movement only becomes wheel events at `zip_xy_to_scroll_mapper`, the last step. To change scroll speed before that step, use `zip_xy_scaler`. `zip_scroll_scaler` affects only wheel events, so it has no effect unless it comes after the mapper.

Scroll snapping comes from the `zmk-scroll-snap` module. `zip_scroll_snap` must come before the scaler, because scaled-down movement is too small to have a useful direction. `SNAP_CARDINAL` never scrolls diagonally. The other modes, `SNAP_DROP`, `SNAP_DIAGONAL` and `SNAP_ROTATE`, are described in the module's README.

### Settings that are easy to get wrong

- **Sensor power-up delay.** The PMW3610 driver initializes the sensor only once, at boot. `CONFIG_PMW3610_ALT_INIT_POWER_UP_EXTRA_DELAY_MS=1000` lets the switched power rail settle first. Without it, a trackball may not be detected.
- **Sensor driver.** This uses the badjeff `zmk-pmw3610-driver` module, with `compatible = "pixart,pmw3610-alt"`. Zephyr's built-in `pixart,pmw3610` driver uses different property names, so do not mix the two.
- **Split event queue.** Keys and both trackballs share one queue on the dongle, and events are dropped when it is full. It is raised from 5 to 32.
- **Sleep.** The halves sleep after 15 minutes idle, ZMK's default timeout. The dongle never sleeps.
- **Screen modifier widget.** The upstream `zmk-dongle-screen` module updates this widget from interrupt context, which can crash the dongle. `config/west.yml` uses a fork that fixes this and also shows a Caps Lock icon while caps word is on. The icon reads private ZMK state, so check it after updating ZMK. If you switch to a version without the fix, set `CONFIG_DONGLE_SCREEN_MODIFIER_ACTIVE=n` in `levels_dongle.conf`.
- **Memory.** The dongle with display uses about 88% of its RAM, or 95% with ZMK Studio. Check the build's memory report before adding features.

## 6. Firmware files

Create a repository with this structure:

```
.github/workflows/build.yml
build.yaml
zephyr/module.yml
config/
  west.yml
  levels.conf
  levels_left.conf
  levels_right.conf
  levels.keymap
boards/shields/levels/
  Kconfig.shield
  Kconfig.defconfig
  levels.dtsi
  levels_left.overlay
  levels_right.overlay
  levels_dongle.overlay
  levels_dongle.conf
```

### File: `.github/workflows/build.yml`

~~~~yaml
name: Build ZMK firmware
on: [push, pull_request, workflow_dispatch]

jobs:
  build:
    uses: zmkfirmware/zmk/.github/workflows/build-user-config.yml@603bc3c75759ae59ead26d7e772f91157833a2e8
~~~~

### File: `build.yaml`

~~~~yaml
---
include:
  - board: nice_nano@2.0.0//zmk
    shield: levels_left
  - board: nice_nano@2.0.0//zmk
    shield: levels_right
  - board: xiao_ble//zmk
    shield: levels_dongle dongle_screen
  - board: xiao_ble//zmk
    shield: levels_dongle dongle_screen
    snippet: studio-rpc-usb-uart
    cmake-args: -DCONFIG_ZMK_STUDIO=y
    artifact-name: levels_dongle-dongle_screen-xiao_ble-studio
  # Only needed to clear stored pairings
  - board: nice_nano@2.0.0//zmk
    shield: settings_reset
  - board: xiao_ble//zmk
    shield: settings_reset
~~~~

### File: `zephyr/module.yml`

~~~~yaml
build:
  settings:
    board_root: .
~~~~

### File: `config/west.yml`

~~~~yaml
manifest:
  remotes:
    - name: zmkfirmware
      url-base: https://github.com/zmkfirmware
    - name: jadenguy
      url-base: https://github.com/jadenguy
    - name: badjeff
      url-base: https://github.com/badjeff
  projects:
    - name: zmk
      remote: zmkfirmware
      revision: 603bc3c75759ae59ead26d7e772f91157833a2e8 # main, 2026-12-06
      import: app/west.yml
    - name: zmk-pmw3610-driver
      remote: badjeff
      revision: 44b4a76b74d293a93cec4ccb7e04cb8d29c10f93 # main, 2026-04-16
    - name: zmk-dongle-screen
      remote: jadenguy
      revision: 302f35a3dfdd85653e334b611941f9075e661cfa # branch caps-word-icon, 2026-12-31
    - name: zmk-scroll-snap
      remote: jadenguy
      revision: 8047ce6a658b57b63188ee47d4afd3161b81a598 # main, 2026-12-28
  self:
    path: config
~~~~

### File: `config/levels.conf`

~~~~ini
CONFIG_USB_DEVICE_MANUFACTURER="Good Great Grand Wonderful"
CONFIG_USB_DEVICE_VID=0xA120
CONFIG_USB_DEVICE_PID=0xA240
~~~~

### File: `config/levels_left.conf`

~~~~ini
CONFIG_SPI=y
CONFIG_INPUT=y
CONFIG_ZMK_POINTING=y
CONFIG_PMW3610_ALT=y
CONFIG_PMW3610_ALT_REPORT_INTERVAL_MIN=10
CONFIG_PMW3610_ALT_INIT_POWER_UP_EXTRA_DELAY_MS=1000
CONFIG_ZMK_SLEEP=y
~~~~

### File: `config/levels_right.conf`

~~~~ini
CONFIG_SPI=y
CONFIG_INPUT=y
CONFIG_ZMK_POINTING=y
CONFIG_PMW3610_ALT=y
CONFIG_PMW3610_ALT_REPORT_INTERVAL_MIN=10
CONFIG_PMW3610_ALT_INIT_POWER_UP_EXTRA_DELAY_MS=1000
CONFIG_ZMK_SLEEP=y
~~~~

### File: `boards/shields/levels/Kconfig.shield`

~~~~kconfig
config SHIELD_LEVELS_DONGLE
  def_bool $(shields_list_contains,levels_dongle)

config SHIELD_LEVELS_LEFT
  def_bool $(shields_list_contains,levels_left)

config SHIELD_LEVELS_RIGHT
  def_bool $(shields_list_contains,levels_right)
~~~~

### File: `boards/shields/levels/Kconfig.defconfig`

~~~~kconfig
if SHIELD_LEVELS_DONGLE

config ZMK_KEYBOARD_NAME
  default "Levels 54BT"

config ZMK_SPLIT_ROLE_CENTRAL
  default y

config ZMK_SPLIT_BLE_CENTRAL_PERIPHERALS
    default 2

endif

if SHIELD_LEVELS_LEFT || SHIELD_LEVELS_RIGHT || SHIELD_LEVELS_DONGLE

config ZMK_SPLIT
  default y

endif
~~~~

### File: `boards/shields/levels/levels_dongle.conf`

~~~~ini
CONFIG_ZMK_SPLIT_BLE_CENTRAL_PERIPHERALS=2

CONFIG_INPUT=y
CONFIG_ZMK_POINTING=y
CONFIG_ZMK_POINTING_SMOOTH_SCROLLING=n

CONFIG_ZMK_SLEEP=n

CONFIG_DONGLE_SCREEN_AMBIENT_LIGHT=n
CONFIG_DONGLE_SCREEN_DEFAULT_BRIGHTNESS=80

# Key and trackball events from both halves share this queue (default 5), and
# events are dropped when it is full.
CONFIG_ZMK_SPLIT_BLE_CENTRAL_POSITION_QUEUE_SIZE=32
~~~~

### File: `boards/shields/levels/levels.dtsi`

~~~~dts
#include <dt-bindings/zmk/matrix_transform.h>
#include <dt-bindings/zmk/input_transform.h>
#include <physical_layouts.dtsi>
#include <input/processors.dtsi>
#include <input/processors/scroll_snap.dtsi>

/ {
  chosen {
    zmk,kscan = &kscan0;
    zmk,physical-layout = &default_layout;
  };

  default_layout: default_layout {
    compatible = "zmk,physical-layout";
    display-name = "Default";
    transform = <&default_transform>;
    keys  //                   w   h    x    y     rot    rx    ry
      = <&key_physical_attrs 100 100    0    0       0     0     0>
      , <&key_physical_attrs 100 100  100    0       0     0     0>
      , <&key_physical_attrs 100 100  200    0       0     0     0>
      , <&key_physical_attrs 100 100  300    0       0     0     0>
      , <&key_physical_attrs 100 100  400    0       0     0     0>
      , <&key_physical_attrs 100 100  500    0       0     0     0>
      , <&key_physical_attrs 100 100  700    0       0     0     0>
      , <&key_physical_attrs 100 100  800    0       0     0     0>
      , <&key_physical_attrs 100 100  900    0       0     0     0>
      , <&key_physical_attrs 100 100 1000    0       0     0     0>
      , <&key_physical_attrs 100 100 1100    0       0     0     0>
      , <&key_physical_attrs 100 100 1200    0       0     0     0>
      , <&key_physical_attrs 100 100    0  100       0     0     0>
      , <&key_physical_attrs 100 100  100  100       0     0     0>
      , <&key_physical_attrs 100 100  200  100       0     0     0>
      , <&key_physical_attrs 100 100  300  100       0     0     0>
      , <&key_physical_attrs 100 100  400  100       0     0     0>
      , <&key_physical_attrs 100 100  500  100       0     0     0>
      , <&key_physical_attrs 100 100  700  100       0     0     0>
      , <&key_physical_attrs 100 100  800  100       0     0     0>
      , <&key_physical_attrs 100 100  900  100       0     0     0>
      , <&key_physical_attrs 100 100 1000  100       0     0     0>
      , <&key_physical_attrs 100 100 1100  100       0     0     0>
      , <&key_physical_attrs 100 100 1200  100       0     0     0>
      , <&key_physical_attrs 100 100    0  200       0     0     0>
      , <&key_physical_attrs 100 100  100  200       0     0     0>
      , <&key_physical_attrs 100 100  200  200       0     0     0>
      , <&key_physical_attrs 100 100  300  200       0     0     0>
      , <&key_physical_attrs 100 100  400  200       0     0     0>
      , <&key_physical_attrs 100 100  500  200       0     0     0>
      , <&key_physical_attrs 100 100  700  200       0     0     0>
      , <&key_physical_attrs 100 100  800  200       0     0     0>
      , <&key_physical_attrs 100 100  900  200       0     0     0>
      , <&key_physical_attrs 100 100 1000  200       0     0     0>
      , <&key_physical_attrs 100 100 1100  200       0     0     0>
      , <&key_physical_attrs 100 100 1200  200       0     0     0>
      , <&key_physical_attrs 100 100    0  300       0     0     0>
      , <&key_physical_attrs 100 100  100  300       0     0     0>
      , <&key_physical_attrs 100 100  200  300       0     0     0>
      , <&key_physical_attrs 100 100  300  300       0     0     0>
      , <&key_physical_attrs 100 100  400  300       0     0     0>
      , <&key_physical_attrs 100 100  500  300       0     0     0>
      , <&key_physical_attrs 100 100  700  300       0     0     0>
      , <&key_physical_attrs 100 100  800  300       0     0     0>
      , <&key_physical_attrs 100 100  900  300       0     0     0>
      , <&key_physical_attrs 100 100 1000  300       0     0     0>
      , <&key_physical_attrs 100 100 1100  300       0     0     0>
      , <&key_physical_attrs 100 100 1200  300       0     0     0>
      , <&key_physical_attrs 100 100  300  400       0     0     0>
      , <&key_physical_attrs 100 100  400  400       0     0     0>
      , <&key_physical_attrs 100 100  500  400       0     0     0>
      , <&key_physical_attrs 100 100  700  400       0     0     0>
      , <&key_physical_attrs 100 100  800  400       0     0     0>
      , <&key_physical_attrs 100 100  900  400       0     0     0>
      ;
    };

  default_transform: keymap_transform0 {
    compatible = "zmk,matrix-transform";
    columns = <12>;
    rows = <5>;
    map = <
      RC(0,0) RC(0,1) RC(0,2) RC(0,3) RC(0,4) RC(0,5)      RC(0,6) RC(0,7) RC(0,8) RC(0,9) RC(0,10) RC(0,11)
      RC(1,0) RC(1,1) RC(1,2) RC(1,3) RC(1,4) RC(1,5)      RC(1,6) RC(1,7) RC(1,8) RC(1,9) RC(1,10) RC(1,11)
      RC(2,0) RC(2,1) RC(2,2) RC(2,3) RC(2,4) RC(2,5)      RC(2,6) RC(2,7) RC(2,8) RC(2,9) RC(2,10) RC(2,11)
      RC(3,0) RC(3,1) RC(3,2) RC(3,3) RC(3,4) RC(3,5)      RC(3,6) RC(3,7) RC(3,8) RC(3,9) RC(3,10) RC(3,11)
                              RC(4,3) RC(4,4) RC(4,5)      RC(4,6) RC(4,7) RC(4,8)
    >;
  };

  kscan0: kscan {
    diode-direction = "col2row";
  };
};


/ {
  split_inputs {
    #address-cells = <1>;
    #size-cells = <0>;

    trackball_split: trackball_split@0 {
      compatible = "zmk,input-split";
      reg = <0>;
    };
    trackball_split2: trackball_split2@1 {
      compatible = "zmk,input-split";
      reg = <1>;
    };
  };

  trackball_listener: trackball_listener {
    compatible = "zmk,input-listener";
    status = "disabled";
    device = <&trackball_split>;
    input-processors = <&zip_xy_scaler 1 4>;

    slowMouse {
      layers = <2>;
      input-processors = <&zip_xy_scaler 1 4>;
      process-next;
    };
  };

  trackball_listener2: trackball_listener2 {
    compatible = "zmk,input-listener";
    status = "disabled";
    device = <&trackball_split2>;
    // Snap to straight or diagonal scrolling. Must come before the scaler. Modes:
    // SNAP_DROP, SNAP_DIAGONAL, SNAP_ROTATE, SNAP_CARDINAL (see the zmk-scroll-snap module).
    input-processors = <&zip_scroll_snap SNAP_CARDINAL>, <&zip_xy_scaler 1 10>, <&zip_xy_to_scroll_mapper>;

    // Runs before the processors above, while events are still X/Y movement, so
    // it needs the XY scaler. Combined with the base 1/10 this gives 1/40.
    slowScroll {
      layers = <2>;
      input-processors = <&zip_xy_scaler 1 4>;
      process-next;
    };
  };
};
~~~~

### File: `boards/shields/levels/levels_left.overlay`

~~~~dts
// vim: set ft=dts:
#include "levels.dtsi"
#include <dt-bindings/zmk/input_transform.h>

&kscan0 {
  compatible = "zmk,kscan-gpio-matrix";
  row-gpios
    = <&pro_micro 21 (GPIO_ACTIVE_HIGH | GPIO_PULL_DOWN)>
    , <&pro_micro 18 (GPIO_ACTIVE_HIGH | GPIO_PULL_DOWN)>
    , <&pro_micro 8  (GPIO_ACTIVE_HIGH | GPIO_PULL_DOWN)>
    , <&pro_micro 7  (GPIO_ACTIVE_HIGH | GPIO_PULL_DOWN)>
    , <&pro_micro 6  (GPIO_ACTIVE_HIGH | GPIO_PULL_DOWN)>
    ;
  col-gpios
    = <&pro_micro 16 GPIO_ACTIVE_HIGH>
    , <&pro_micro 20 GPIO_ACTIVE_HIGH>
    , <&pro_micro 19 GPIO_ACTIVE_HIGH>
    , <&pro_micro 10 GPIO_ACTIVE_HIGH>
    , <&pro_micro 9  GPIO_ACTIVE_HIGH>
    , <&pro_micro 15 GPIO_ACTIVE_HIGH>
    ;
};

&pinctrl {
  spi0_default: spi0_default {
    group1 {
      psels
        = <NRF_PSEL(SPIM_SCK,  0, 20)>
        , <NRF_PSEL(SPIM_MOSI, 0, 17)>
        , <NRF_PSEL(SPIM_MISO, 0, 17)>
        ;
    };
  };
  spi0_sleep: spi0_sleep {
    group1 {
      psels
        = <NRF_PSEL(SPIM_SCK,  0, 20)>
        , <NRF_PSEL(SPIM_MOSI, 0, 17)>
        , <NRF_PSEL(SPIM_MISO, 0, 17)>
        ;
      low-power-enable;
    };
  };
};

&spi0 {
  compatible = "nordic,nrf-spim";
  status = "okay";
  pinctrl-0 = <&spi0_default>;
  pinctrl-1 = <&spi0_sleep>;
  pinctrl-names = "default", "sleep";
  cs-gpios = <&gpio0 22 GPIO_ACTIVE_LOW>;

  trackball2: trackball2@0 {
    status = "okay";
    compatible = "pixart,pmw3610-alt";
    reg = <0>;
    spi-max-frequency = <2000000>;
    irq-gpios = <&gpio0 24 (GPIO_ACTIVE_LOW | GPIO_PULL_UP)>;
    cpi = <600>;
    swap-xy;
    invert-x;
    invert-y;
    evt-type = <INPUT_EV_REL>;
    x-input-code = <INPUT_REL_X>;
    y-input-code = <INPUT_REL_Y>;
  };
};

&trackball_split2 {
  device = <&trackball2>;
};

&trackball_split {
  status = "disabled";
};
~~~~

### File: `boards/shields/levels/levels_right.overlay`

~~~~dts
// vim: set ft=dts:
#include "levels.dtsi"
#include <dt-bindings/zmk/input_transform.h>

&default_transform {
  col-offset = <6>;
};

&kscan0 {
  compatible = "zmk,kscan-gpio-matrix";
  row-gpios
    = <&pro_micro 21 (GPIO_ACTIVE_HIGH | GPIO_PULL_DOWN)>
    , <&pro_micro 18 (GPIO_ACTIVE_HIGH | GPIO_PULL_DOWN)>
    , <&pro_micro 8  (GPIO_ACTIVE_HIGH | GPIO_PULL_DOWN)>
    , <&pro_micro 7  (GPIO_ACTIVE_HIGH | GPIO_PULL_DOWN)>
    , <&pro_micro 6  (GPIO_ACTIVE_HIGH | GPIO_PULL_DOWN)>
    ;
  col-gpios
    = <&pro_micro 15 GPIO_ACTIVE_HIGH>
    , <&pro_micro 9  GPIO_ACTIVE_HIGH>
    , <&pro_micro 10 GPIO_ACTIVE_HIGH>
    , <&pro_micro 19 GPIO_ACTIVE_HIGH>
    , <&pro_micro 20 GPIO_ACTIVE_HIGH>
    , <&pro_micro 16 GPIO_ACTIVE_HIGH>
    ;
};

&pinctrl {
  spi0_default: spi0_default {
    group1 {
      psels
        = <NRF_PSEL(SPIM_SCK,  0, 20)>
        , <NRF_PSEL(SPIM_MOSI, 0, 17)>
        , <NRF_PSEL(SPIM_MISO, 0, 17)>
        ;
    };
  };
  spi0_sleep: spi0_sleep {
    group1 {
      psels
        = <NRF_PSEL(SPIM_SCK,  0, 20)>
        , <NRF_PSEL(SPIM_MOSI, 0, 17)>
        , <NRF_PSEL(SPIM_MISO, 0, 17)>
        ;
      low-power-enable;
    };
  };
};

&spi0 {
  compatible = "nordic,nrf-spim";
  status = "okay";
  pinctrl-0 = <&spi0_default>;
  pinctrl-1 = <&spi0_sleep>;
  pinctrl-names = "default", "sleep";
  cs-gpios = <&gpio0 22 GPIO_ACTIVE_LOW>;

  trackball: trackball@0 {
    status = "okay";
    compatible = "pixart,pmw3610-alt";
    reg = <0>;
    spi-max-frequency = <2000000>;
    irq-gpios = <&gpio0 24 (GPIO_ACTIVE_LOW | GPIO_PULL_UP)>;
    cpi = <2400>;
    swap-xy;
    invert-x;
    invert-y;
    evt-type = <INPUT_EV_REL>;
    x-input-code = <INPUT_REL_X>;
    y-input-code = <INPUT_REL_Y>;
  };
};

&trackball_split {
  device = <&trackball>;
};

&trackball_split2 {
  status = "disabled";
};
~~~~

### File: `boards/shields/levels/levels_dongle.overlay`

~~~~dts
// vim: set ft=dts:

#include "levels.dtsi"

/ {
  chosen {
    zmk,kscan = &mock_kscan;
   };

  mock_kscan: mock_kscan_0 {
    compatible = "zmk,kscan-mock";
    columns = <0>;
    rows = <0>;
    events = <0>;
  };
};

&trackball_listener {
  status = "okay";
};

&trackball_listener2 {
  status = "okay";
};
~~~~

### File: `config/levels.keymap`

~~~~dts
#include <behaviors.dtsi>
#include <dt-bindings/zmk/bt.h>
#include <dt-bindings/zmk/keys.h>
#include <dt-bindings/zmk/outputs.h>
#include <dt-bindings/zmk/pointing.h>

/ {
    combos {
        compatible = "zmk,combos";

        LNumPad {
            bindings = <&tog 7>;
            key-positions = <36 24>;
            layers = <0 1 2 3 4 5 6 7 8>;
        };

        RNumPad {
            bindings = <&tog 7>;
            key-positions = <47 35>;
        };

        Game {
            bindings = <&tog 9>;
            key-positions = <23 35>;
            layers = <0 1 2 3 4 5 6 7 8 9>;
        };

        GameFull {
            bindings = <&tog 10>;
            key-positions = <11 23>;
            layers = <9 10>;
        };

        GameFullExit {
            bindings = <&to 0>;
            key-positions = <23 35>;
            layers = <10>;
        };

        BTClearAll {
            bindings = <&bt BT_CLR_ALL>;
            key-positions = <0 36>;
            layers = <0 1 2 3 4 5 6 7 8>;
        };

        BT1 {
            bindings = <&bt_profile1>;
            key-positions = <0 1>;
            layers = <0 1 2 3 4 5 6 7 8>;
        };

        BT2 {
            bindings = <&bt_profile2>;
            key-positions = <0 2>;
            layers = <0 1 2 3 4 5 6 7 8>;
        };

        BT3 {
            bindings = <&bt_profile3>;
            key-positions = <0 3>;
            layers = <0 1 2 3 4 5 6 7 8>;
        };

        BT4 {
            bindings = <&bt_profile4>;
            key-positions = <0 4>;
            layers = <0 1 2 3 4 5 6 7 8>;
        };

        BT5 {
            bindings = <&bt_profile5>;
            key-positions = <0 5>;
            layers = <0 1 2 3 4 5 6 7 8>;
        };

        Studio {
            bindings = <&studio_unlock>;
            key-positions = <0 11>;
        };

        LClick {
            bindings = <&mkp LCLK>;
            key-positions = <18 19>;
        };

        RClick {
            bindings = <&mkp RCLK>;
            key-positions = <19 20>;
            layers = <0 1 2 3 4 5 6 7 8 10>;
        };

        ResetDongle {
            bindings = <&bootloader>;
            key-positions = <41 42>;
            layers = <0 1 2 3 4 5 6 7 8>;
        };

        UsbOut {
            bindings = <&out OUT_USB>;
            key-positions = <0 12>;
            layers = <0 1 2 3 4 5 6 7 8>;
        };
    };

    macros {
        bt_profile1: bt_profile1 {
            compatible = "zmk,behavior-macro";
            #binding-cells = <0>;
            bindings = <&out OUT_BLE &bt BT_SEL 0>;
        };

        bt_profile2: bt_profile2 {
            compatible = "zmk,behavior-macro";
            #binding-cells = <0>;
            bindings = <&out OUT_BLE &bt BT_SEL 1>;
        };

        bt_profile3: bt_profile3 {
            compatible = "zmk,behavior-macro";
            #binding-cells = <0>;
            bindings = <&out OUT_BLE &bt BT_SEL 2>;
        };

        bt_profile4: bt_profile4 {
            compatible = "zmk,behavior-macro";
            #binding-cells = <0>;
            bindings = <&out OUT_BLE &bt BT_SEL 3>;
        };

        bt_profile5: bt_profile5 {
            compatible = "zmk,behavior-macro";
            #binding-cells = <0>;
            bindings = <&out OUT_BLE &bt BT_SEL 4>;
        };
    };

    behaviors {
        hml: hml {
            compatible = "zmk,behavior-hold-tap";
            bindings = <&kp>, <&kp>;

            #binding-cells = <2>;
            tapping-term-ms = <190>;
            quick-tap-ms = <175>;
            require-prior-idle-ms = <150>;
            flavor = "balanced";
            hold-trigger-key-positions = <6 7 8 9 10 11 18 19 20 21 22 23 30 31 32 33 34 35 42 43 44 45 46 47 51 52 53 50 49 48>;
            hold-trigger-on-release;
        };

        hmr: hmr {
            compatible = "zmk,behavior-hold-tap";
            bindings = <&kp>, <&kp>;

            #binding-cells = <2>;
            tapping-term-ms = <190>;
            quick-tap-ms = <175>;
            require-prior-idle-ms = <150>;
            flavor = "balanced";
            hold-trigger-key-positions = <0 1 5 12 13 14 15 16 17 24 25 26 27 28 29 36 37 38 39 40 41 48 49 50 4 3 15 2 51 52 53>;
            hold-trigger-on-release;
        };
    };

    keymap {
        compatible = "zmk,keymap";

        base {
            display-name = "Base";
            bindings = <
&none  &mkp MB4         &mkp RCLK        &mkp MCLK     &mkp LCLK          &mkp MB5     &mkp MB4         &mkp LCLK           &mkp MCLK     &mkp RCLK    &mkp MB5          &kp C_VOLUME_UP
&mo 8  &kp Q            &kp W            &kp F         &kp P              &kp B        &kp J            &kp L               &kp U         &kp Y        &kp SQT           &kp C_VOL_DN
&mo 8  &hml LEFT_GUI A  &hml LEFT_ALT R  &hml LCTRL S  &hml LEFT_SHIFT T  &kp G        &kp M            &hmr RIGHT_SHIFT N  &hmr RCTRL E  &hmr RALT I  &hmr RIGHT_GUI O  &mo 8
&mo 7  &kp Z            &kp X            &kp C         &kp D              &kp V        &kp K            &kp H               &kp COMMA     &kp DOT      &kp SLASH         &mo 7
                                         &lt 3 ESCAPE  &lt 1 SPACE        &lt 2 TAB    &lt 5 BACKSPACE  &lt 4 ENTER         &lt 6 DELETE
            >;
        };

        nav {
            bindings = <
&none   &none         &none         &none      &none           &none    &none           &none           &none         &none       &none       &trans
&none   &none         &none         &none      &none           &none    &kp K_UNDO      &kp K_REDO      &kp K_PASTE   &kp K_COPY  &kp K_CUT   &trans
&none   &kp LEFT_GUI  &kp LEFT_ALT  &kp LCTRL  &kp LEFT_SHIFT  &none    &kp LEFT_ARROW  &kp DOWN_ARROW  &kp UP_ARROW  &kp RIGHT   &caps_word  &none
&trans  &none         &none         &none      &none           &none    &kp HOME        &kp PAGE_DOWN   &kp PAGE_UP   &kp END     &kp INS     &trans
                                    &none      &none           &none    &kp BACKSPACE   &kp ENTER       &kp DELETE
            >;

            display-name = "Navi";
        };

        mouse {
            display-name = "Mouse";
            bindings = <
&trans  &trans          &trans          &trans        &trans           &trans    &trans          &trans          &trans        &trans           &trans  &trans
&none   &mmv MOVE_LEFT  &mmv MOVE_DOWN  &mmv MOVE_UP  &mmv MOVE_RIGHT  &none     &none           &none           &none         &none            &none   &trans
&none   &kp LGUI        &kp LALT        &kp LCTRL     &kp LSHFT        &none     &mmv MOVE_LEFT  &mmv MOVE_DOWN  &mmv MOVE_UP  &mmv MOVE_RIGHT  &none   &trans
&trans  &msc SCRL_LEFT  &msc SCRL_DOWN  &msc SCRL_UP  &msc SCRL_RIGHT  &none     &msc SCRL_LEFT  &msc SCRL_DOWN  &msc SCRL_UP  &msc SCRL_RIGHT  &none   &trans
                                        &none         &none            &none     &mkp RCLK       &mkp LCLK       &mkp MCLK
            >;
        };

        media {
            bindings = <
&none   &none     &none     &none      &none      &none    &none           &none              &none            &none       &none  &trans
&none   &none     &none     &none      &none      &none    &none           &none              &none            &none       &none  &trans
&none   &kp LGUI  &kp LALT  &kp LCTRL  &kp LSHFT  &none    &kp C_PREVIOUS  &kp C_VOLUME_DOWN  &kp C_VOLUME_UP  &kp C_NEXT  &none  &none
&trans  &none     &none     &none      &none      &none    &none           &none              &none            &none       &none  &trans
                            &none      &none      &none    &kp C_AC_STOP   &kp C_PLAY         &none
            >;

            display-name = "Media";
        };

        num {
            display-name = "Numbers";
            bindings = <
&none   &none             &none   &none       &none         &none                &none  &none            &none      &none          &none        &trans
&none   &kp LEFT_BRACKET  &kp N7  &kp N8      &kp N9        &kp RIGHT_BRACKET    &none  &none            &none      &none          &bootloader  &trans
&none   &kp SEMICOLON     &kp N4  &kp N5      &kp NUMBER_6  &kp EQUAL            &none  &kp RIGHT_SHIFT  &kp RCTRL  &kp RIGHT_ALT  &kp RWIN     &none
&trans  &kp GRAVE         &kp N1  &kp N2      &kp N3        &kp BSLH             &none  &none            &none      &none          &none        &trans
                                  &kp PERIOD  &kp N0        &kp MINUS            &none  &none            &none
            >;
        };

        sym {
            display-name = "Symbols";
            bindings = <
&none   &none           &none            &none                 &none                  &none              &none  &none      &none      &none          &none      &trans
&none   &kp LEFT_BRACE  &kp AMPERSAND    &kp ASTERISK          &kp LEFT_PARENTHESIS   &kp RIGHT_BRACE    &none  &none      &none      &none          &none      &trans
&none   &kp COLON       &kp DOLLAR       &kp PERCENT           &kp CARET              &kp PLUS           &none  &kp LSHFT  &kp RCTRL  &kp RIGHT_ALT  &kp RMETA  &none
&trans  &kp TILDE       &kp EXCLAMATION  &kp AT_SIGN           &kp HASH               &kp PIPE           &none  &none      &none      &none          &none      &trans
                                         &kp LEFT_PARENTHESIS  &kp RIGHT_PARENTHESIS  &kp UNDERSCORE     &none  &none      &none
            >;
        };

        func {
            display-name = "F-Keys";
            bindings = <
&none   &none    &none   &none              &none      &none              &none  &none      &none      &none     &none     &trans
&none   &kp F12  &kp F7  &kp F8             &kp F9     &kp PRINTSCREEN    &none  &none      &none      &none     &none     &trans
&none   &kp F11  &kp F4  &kp F5             &kp F6     &kp SCROLLLOCK     &none  &kp RSHFT  &kp LCTRL  &kp RALT  &kp RWIN  &none
&trans  &kp F10  &kp F1  &kp F2             &kp F3     &kp PAUSE_BREAK    &none  &none      &none      &none     &none     &trans
                         &kp K_APPLICATION  &kp SPACE  &kp TAB            &none  &none      &none
            >;
        };

        numpad {
            bindings = <
&none   &none           &none           &none      &none  &none    &kp KP_NUMLOCK  &kp DEL  &kp FSLH  &kp STAR  &kp MINUS  &none
&none   &none           &kp UP_ARROW    &none      &none  &none    &none           &kp N7   &kp N8    &kp N9    &kp PLUS   &none
&none   &kp LEFT_ARROW  &kp DOWN_ARROW  &kp RIGHT  &none  &none    &none           &kp N4   &kp N5    &kp N6    &kp RET    &none
&trans  &none           &none           &none      &none  &none    &none           &kp N1   &kp N2    &kp N3    &kp RET    &trans
                                        &none      &none  &none    &none           &kp N0   &kp DOT
            >;

            display-name = "NumPad";
        };

        bt {
            bindings = <
&out OUT_TOG  &none       &none       &none  &none  &none          &none        &none  &none  &none  &none  &none
&none         &bt BT_PRV  &bt BT_NXT  &none  &none  &bt BT_CLR     &none        &none  &none  &none  &none  &none
&out OUT_TOG  &none       &none       &none  &none  &none          &none        &none  &none  &none  &none  &none
&none         &none       &none       &none  &none  &bootloader    &bootloader  &none  &none  &none  &none  &none
                                      &none  &none  &none          &none        &none  &none
            >;

            display-name = "Bluetooth";
        };

        game_arrows {
            display-name = "Game+";
            bindings = <
&none      &kp N1  &kp N2  &kp N3   &kp N4     &kp N5      &mkp MB4  &mkp LCLK       &mkp MCLK       &mkp RCLK  &mkp MB5  &kp C_VOLUME_UP
&kp TAB    &kp Q   &kp W   &kp E    &kp R      &kp T       &none     &none           &kp UP_ARROW    &none      &none     &kp C_VOL_DN
&kp LSHFT  &kp A   &kp S   &kp D    &kp F      &kp G       &none     &kp LEFT_ARROW  &kp DOWN_ARROW  &kp RIGHT  &none     &none
&kp LCTRL  &kp Z   &kp X   &kp C    &kp V      &kp B       &none     &none           &none           &none      &none     &none
                           &kp ESC  &kp SPACE  &kp LALT    &kp BSPC  &kp RET         &kp DEL
            >;
        };

        game {
            display-name = "Game";
            bindings = <
&trans  &trans  &trans  &trans  &trans  &trans    &kp N6  &kp N7  &kp N8     &kp N9   &kp N0    &trans
&trans  &trans  &trans  &trans  &trans  &trans    &kp Y   &kp U   &kp I      &kp O    &kp P     &trans
&trans  &trans  &trans  &trans  &trans  &trans    &kp H   &kp J   &kp K      &kp L    &kp SEMI  &kp SQT
&trans  &trans  &trans  &trans  &trans  &trans    &kp N   &kp M   &kp COMMA  &kp DOT  &kp FSLH  &none
                        &trans  &trans  &trans    &trans  &trans  &trans
            >;
        };
    };
};
~~~~

## 7. Build

### With GitHub Actions

Push the files to a GitHub repository. The workflow builds every entry in `build.yaml` and attaches the `.uf2` files to the run as an artifact.

### Locally

Set up the [ZMK native toolchain](https://zmk.dev/docs/development/local-toolchain/setup/native), but use this repository's `config/west.yml` as the west manifest so the pinned versions are fetched. From the west workspace, where `$REPO` is the absolute path to this repository:

```sh
west build -p -s zmk/app -d build/left -b nice_nano@2.0.0//zmk -- \
  -DSHIELD=levels_left -DZMK_CONFIG=$REPO/config -DZMK_EXTRA_MODULES=$REPO

west build -p -s zmk/app -d build/right -b nice_nano@2.0.0//zmk -- \
  -DSHIELD=levels_right -DZMK_CONFIG=$REPO/config -DZMK_EXTRA_MODULES=$REPO

west build -p -s zmk/app -d build/dongle -b xiao_ble//zmk -- \
  "-DSHIELD=levels_dongle dongle_screen" -DZMK_CONFIG=$REPO/config -DZMK_EXTRA_MODULES=$REPO
```

For the ZMK Studio version of the dongle, add `-S studio-rpc-usb-uart` before `--` and `-DCONFIG_ZMK_STUDIO=y` after it. The firmware is written to `build/<name>/zephyr/zmk.uf2`.

## 8. Flash and pair

1. Connect a device by USB and double-tap its reset button. It appears as a USB drive.
2. Copy the matching `.uf2` file to the drive. The device restarts by itself.
3. Repeat for the other two devices. Each half needs its own file.
4. Power on all three devices near each other. The halves pair with the dongle automatically.

If a half does not connect, or you are replacing a device in an existing set, flash `settings_reset` to **all three** devices and then flash the normal firmware again. This also erases the dongle's pairings with computers.

## 9. Check that it works

1. All 54 keys register, and each matches its position in section 4.
   - A whole row or column missing: check that pin's wiring.
   - No keys on one half: check the diode direction, then the pairing.
2. The right ball moves the pointer and the left ball scrolls.
   - A ball does nothing: check SDIO, NCS and MOTION, then the module's supply voltage.
   - Movement is reversed or rotated: the sensor is mounted differently from the original. Adjust `invert-x`, `invert-y` or `swap-xy` in that half's overlay.
3. The dongle's screen shows the active layer and the battery level of the halves.
4. Combo 0 + 12 selects USB output, and 0 + 1 selects Bluetooth profile 1.

If you use ZMK Studio, connect the dongle by USB, open <https://zmk.studio> in Chrome or Edge, and press 0 + 11 to unlock. Changes saved in Studio override `levels.keymap` until you choose "Restore Stock Settings".

#!/usr/bin/env bash
#
# Build the firmware locally on macOS, using the same targets as GitHub Actions
# (the "include" list in build.yaml).
#
#   ./build-local.sh              build every target
#   ./build-local.sh left dongle  build only targets whose shield matches a word
#   ./build-local.sh --update     fetch the latest ZMK and modules, then build
#
# The first run installs everything into ~/zmk-workspace (set ZMK_WORKSPACE to
# use another folder). Firmware ends up in ~/zmk-workspace/firmware.

set -euo pipefail

SDK_VERSION=0.17.0 # must match SDK_VERSION in ZMK's Zephyr fork
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
WS=${ZMK_WORKSPACE:-$HOME/zmk-workspace}
SDK=$WS/zephyr-sdk-$SDK_VERSION

step() { printf '\n==> %s\n' "$*"; }
die() { echo "error: $*" >&2; exit 1; }

update=false
filters=()
for arg in "$@"; do
  case $arg in
    -h | --help) sed -n '3,/^$/s/^# \{0,1\}//p' "$0"; exit ;;
    --update) update=true ;;
    -*) die "unknown option: $arg" ;;
    *) filters+=("$arg") ;;
  esac
done

[ "$(uname -s)" = Darwin ] || die "this script only supports macOS"

# 1. Build tools
missing=()
for tool in cmake ninja dtc; do
  command -v "$tool" >/dev/null || missing+=("$tool")
done
if [ ${#missing[@]} -gt 0 ]; then
  command -v brew >/dev/null || die "install Homebrew first: https://brew.sh"
  step "Installing ${missing[*]}"
  brew install "${missing[@]}"
fi

mkdir -p "$WS/config" "$WS/firmware"
cd "$WS"

# 2. Python tools
if [ ! -f venv/.ready ]; then
  step "Installing Python tools"
  python3 -m venv venv
  venv/bin/pip install -q west pyelftools pyyaml pykwalify packaging \
    jsonschema protobuf grpcio-tools setuptools
  touch venv/.ready
fi
export PATH=$WS/venv/bin:$PATH

# 3. ARM compiler
if [ ! -x "$SDK/arm-zephyr-eabi/bin/arm-zephyr-eabi-gcc" ]; then
  step "Installing Zephyr SDK $SDK_VERSION"
  case $(uname -m) in
    arm64) host=macos-aarch64 ;;
    *) host=macos-x86_64 ;;
  esac
  url=https://github.com/zephyrproject-rtos/sdk-ng/releases/download/v$SDK_VERSION
  curl -fL "$url/zephyr-sdk-${SDK_VERSION}_${host}_minimal.tar.xz" -o sdk.tar.xz
  curl -fL "$url/toolchain_${host}_arm-zephyr-eabi.tar.xz" -o toolchain.tar.xz
  tar xf sdk.tar.xz
  tar xf toolchain.tar.xz -C "$SDK"
  rm sdk.tar.xz toolchain.tar.xz
fi

# 4. ZMK, Zephyr and modules. Runs again whenever config/west.yml changes, for
#    example after switching to a branch that uses different modules.
if $update || ! cmp -s "$REPO/config/west.yml" .west.yml.synced; then
  step "Fetching ZMK and modules"
  cp "$REPO/config/west.yml" config/west.yml
  [ -d .west ] || west init -l config
  west update --narrow -o=--depth=1
  cp config/west.yml .west.yml.synced
fi

# 5. Build
export ZEPHYR_BASE=$WS/zephyr
export ZEPHYR_TOOLCHAIN_VARIANT=zephyr
export ZEPHYR_SDK_INSTALL_DIR=$SDK
unset CPATH # keeps host headers, such as Homebrew's, away from the ARM compiler

targets=$(python3 - "$REPO/build.yaml" <<'PY'
import sys, yaml
matrix = yaml.safe_load(open(sys.argv[1]))
# GitHub's build ignores zmk-extra-modules too
known = {"board", "shield", "zmk-extra-modules"}
extra = (set(matrix) - {"include"}) | {k for t in matrix["include"] for k in t if k not in known}
if extra:
    sys.exit("build-local.sh does not support these build.yaml keys: " + ", ".join(sorted(extra)))
for t in matrix["include"]:
    print(t["board"], t["shield"], sep="\t")
PY
)

built=()
while IFS=$'\t' read -r board shield; do
  if [ ${#filters[@]} -gt 0 ]; then
    match=false
    for word in "${filters[@]}"; do
      [[ $shield == *"$word"* ]] && match=true
    done
    $match || continue
  fi

  # "levels_dongle dongle_screen" on xiao_ble//zmk -> levels_dongle-dongle_screen-xiao_ble
  name=${shield// /-}-${board%%[@/]*}
  step "Building $name"
  west build -p always -s zmk/app -d "build/$name" -b "$board" -- \
    "-DSHIELD=$shield" \
    "-DZMK_CONFIG=$REPO/config" \
    "-DZMK_EXTRA_MODULES=$REPO" \
    "-DZephyr_DIR=$ZEPHYR_BASE/share/zephyr-package/cmake" </dev/null
  cp "build/$name/zephyr/zmk.uf2" "firmware/$name.uf2"
  built+=("$WS/firmware/$name.uf2")
done <<<"$targets"

[ ${#built[@]} -gt 0 ] || die "no target in build.yaml matches: ${filters[*]}"
step "Done"
printf '%s\n' "${built[@]}"

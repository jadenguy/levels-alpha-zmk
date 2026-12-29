#!/usr/bin/env bash
#
# Build the firmware locally on macOS, using the same targets as GitHub Actions
# (the "include" list in build.yaml).
#
#   ./build-local.sh              build every target
#   ./build-local.sh left dongle  build only targets whose name matches a word
#   ./build-local.sh studio       build only the dongle with ZMK Studio
#   ./build-local.sh --update     fetch the latest ZMK and modules, then build
#
# The first run installs everything into ~/zmk-workspace (set ZMK_WORKSPACE to
# use another folder). Firmware ends up in ~/zmk-workspace/firmware, along with a
# commit_info.txt describing the most recent build. Every run also saves its files
# as a new zip in ~/zmk-workspace/firmware/archive, so you can go back to it later.




####### SETUP #######
# Run These Commands:



# brew install cmake ninja dtc
# mkdir -p ~/zmk-workspace && cd ~/zmk-workspace

# # Python tools
# python3 -m venv venv
# venv/bin/pip install west pyelftools pyyaml pykwalify packaging jsonschema protobuf grpcio-tools setuptools

# # ARM compiler (Zephyr SDK 0.17.0, the version ZMK's Zephyr asks for)
# base=https://github.com/zephyrproject-rtos/sdk-ng/releases/download/v0.17.0
# curl -fLO $base/zephyr-sdk-0.17.0_macos-aarch64_minimal.tar.xz
# curl -fLO $base/toolchain_macos-aarch64_arm-zephyr-eabi.tar.xz
# tar xf zephyr-sdk-0.17.0_macos-aarch64_minimal.tar.xz
# tar xf toolchain_macos-aarch64_arm-zephyr-eabi.tar.xz -C zephyr-sdk-0.17.0

# # ZMK, Zephyr and modules
# cp -R ~/Code/levels-alpha-zmk/config .
# venv/bin/west init -l config
# venv/bin/west update --narrow -o=--depth=1




####### BASH SETUP #######
# Add to ~/.zshrc, then open a new terminal:


# zmkbuild() (
#   ws=~/zmk-workspace
#   repo=~/Code/levels-alpha-zmk
#   shield=$1
#   board=${2:-nice_nano@2.0.0//zmk}
#   export PATH=$ws/venv/bin:$PATH
#   export ZEPHYR_BASE=$ws/zephyr
#   export ZEPHYR_TOOLCHAIN_VARIANT=zephyr
#   export ZEPHYR_SDK_INSTALL_DIR=$ws/zephyr-sdk-0.17.0
#   cd $ws && mkdir -p firmware &&
#   west build -p always -s zmk/app -d build/$shield -b $board -- \
#     -DSHIELD=$shield \
#     -DZMK_CONFIG=$repo/config \
#     -DZMK_EXTRA_MODULES=$repo \
#     -DZephyr_DIR=$ZEPHYR_BASE/share/zephyr-package/cmake &&
#   cp build/$shield/zephyr/zmk.uf2 firmware/$shield.uf2 &&
#   echo "Built $ws/firmware/$shield.uf2"
# )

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
known = {"board", "shield", "snippet", "cmake-args", "artifact-name", "zmk-extra-modules"}
extra = (set(matrix) - {"include"}) | {k for t in matrix["include"] for k in t if k not in known}
if extra:
    sys.exit("build-local.sh does not support these build.yaml keys: " + ", ".join(sorted(extra)))
for t in matrix["include"]:
    print(t["board"], t["shield"], t.get("snippet", ""), t.get("cmake-args", ""), t.get("artifact-name", ""), sep="|")
PY
)

# Read the commit details before building, in case the repo changes meanwhile
repo_git() { git -C "$REPO" "$@"; }
sha=$(repo_git rev-parse HEAD)
changes=$(repo_git status --short)
origin=$(repo_git remote get-url origin 2>/dev/null || echo unknown)
commit_info=$(
  echo "ZMK Firmware Build Information"
  echo "============================="
  echo "Commit SHA: $sha"
  echo "Short SHA: ${sha:0:7}"
  echo "Branch: $(repo_git rev-parse --abbrev-ref HEAD)"
  repo_git log -1 --pretty=format:'Commit Message: %s%nCommit Author: %an <%ae>%nCommit Date: %ci%n'
  echo "Build Date: $(date -u)"
  echo "Repository: $(sed -E 's#^.*github\.com[:/]##; s#\.git$##' <<<"$origin")"
  echo "Workflow Run: local build"
)
rm -f firmware/commit_info.txt # don't leave an outdated one if a build fails

built=()
names=""
studio=""
while IFS='|' read -r board shield snippet cmake_args artifact; do
  # "levels_dongle dongle_screen" on xiao_ble//zmk -> levels_dongle-dongle_screen-xiao_ble
  name=${artifact:-${shield// /-}-${board%%[@/]*}}

  if [ ${#filters[@]} -gt 0 ]; then
    match=false
    for word in "${filters[@]}"; do
      [[ "$shield $name" == *"$word"* ]] && match=true
    done
    $match || continue
  fi

  step "Building $name"
  # $cmake_args is unquoted on purpose: it can hold several arguments
  west build -p always -s zmk/app -d "build/$name" -b "$board" \
    ${snippet:+-S "$snippet"} -- \
    "-DSHIELD=$shield" \
    "-DZMK_CONFIG=$REPO/config" \
    "-DZMK_EXTRA_MODULES=$REPO" \
    "-DZephyr_DIR=$ZEPHYR_BASE/share/zephyr-package/cmake" \
    $cmake_args </dev/null
  cp "build/$name/zephyr/zmk.uf2" "firmware/$name.uf2"
  built+=("$WS/firmware/$name.uf2")
  names+="${names:+, }$name"
  if [[ $cmake_args == *CONFIG_ZMK_STUDIO=y* ]]; then
    studio+="${studio:+, }$name"
  fi
done <<<"$targets"

[ ${#built[@]} -gt 0 ] || die "no target in build.yaml matches: ${filters[*]}"

# 6. Commit info, like the one in the GitHub Actions firmware package
{
  echo "$commit_info"
  echo
  echo "Boards built: $names"
  echo "Studio enabled on: ${studio:-none}"
  echo
  if [ -n "$changes" ]; then
    echo "This firmware was built from commit $sha plus uncommitted changes:"
    echo "$changes"
  else
    echo "This firmware was built from commit $sha"
  fi
} >firmware/commit_info.txt

# 7. Keep a copy of this run's files, named by build time and commit, for example
#    levels-20261228-155936-da4e43d.zip ("-modified" means uncommitted changes)
zip_file=$WS/firmware/archive/levels-$(date +%Y%m%d-%H%M%S)-${sha:0:7}${changes:+-modified}.zip
mkdir -p "$WS/firmware/archive"
zip -qj "$zip_file" "${built[@]}" firmware/commit_info.txt

step "Done"
cat firmware/commit_info.txt
echo
printf '%s\n' "${built[@]}" "$WS/firmware/commit_info.txt" "$zip_file"

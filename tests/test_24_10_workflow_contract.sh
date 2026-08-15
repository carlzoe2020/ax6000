#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workflow="$repo_root/.github/workflows/build-24.10.yml"
customizer="$repo_root/scripts/customize-24.10.sh"

test -s "$workflow"
test -s "$customizer"

grep -Fq 'REPO_URL: https://github.com/padavanonly/immortalwrt-mt798x-6.6' "$workflow"
grep -Fq 'REPO_BRANCH: openwrt-24.10-6.6' "$workflow"
grep -Fq 'CONFIG_TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod=y' "$workflow"
grep -Fq '*xiaomi_redmi-router-ax6000-ubootmod-squashfs-sysupgrade.bin' "$workflow"
grep -Fq 'Refusing unexpected AX6000 image' "$workflow"
grep -Fq 'Redmi-AX6000-ImmortalWrt-24.10-6.6-Hanwckf-110M-OpenClash-Argon' "$workflow"

grep -Fq 'PACKAGE_firewall4' "$customizer"
grep -Fq 'PACKAGE_luci-app-openclash' "$customizer"
grep -Fq 'PACKAGE_luci-theme-argon' "$customizer"
grep -Fq 'PACKAGE_luci-app-argon-config' "$customizer"
grep -Fq 'PACKAGE_kmod-nft-tproxy' "$customizer"
grep -Fq '192.168.6.1' "$customizer"
grep -Fq '255.255.255.0' "$customizer"
grep -Fq '#5e72e4' "$customizer"
grep -Fq 'openwrt-24.10-6.6' "$customizer"

# The independent 23.05.7 workflow must remain available.
grep -Fq 'v23.05.7' "$repo_root/.github/workflows/build.yml"
grep -Fq 'CONFIG_TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000=y' \
  "$repo_root/.github/workflows/build.yml"


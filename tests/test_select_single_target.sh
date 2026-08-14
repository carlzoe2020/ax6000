#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
customizer="$repo_root/scripts/customize.sh"

target_script="$({
  sed -n '1,/^# ---- Remove extra LuCI applications/p' "$customizer"
} | sed '$d')"

test_dir="$(mktemp -d)"
trap 'rm -rf "$test_dir"' EXIT

cat > "$test_dir/.config" <<'EOF'
CONFIG_TARGET_mediatek=y
CONFIG_TARGET_mediatek_filogic=y
CONFIG_TARGET_MULTI_PROFILE=y
CONFIG_TARGET_PER_DEVICE_ROOTFS=y
CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_glinet_gl-mt6000=y
CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000=y
CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-stock=y
CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod=y
EOF

(cd "$test_dir" && bash -euo pipefail -c "$target_script")

grep -qx 'CONFIG_TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000=y' \
  "$test_dir/.config"
! grep -q '^CONFIG_TARGET_MULTI_PROFILE=y$' "$test_dir/.config"
! grep -q '^CONFIG_TARGET_PER_DEVICE_ROOTFS=y$' "$test_dir/.config"
! grep -q '^CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_.*=y$' "$test_dir/.config"
! grep -q '^CONFIG_TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-stock=y$' \
  "$test_dir/.config"
! grep -q '^CONFIG_TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod=y$' \
  "$test_dir/.config"

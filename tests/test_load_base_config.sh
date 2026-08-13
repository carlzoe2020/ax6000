#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workflow="$repo_root/.github/workflows/build.yml"
fixture="$repo_root/tests/fixtures/upstream-openwrt/defconfig/mt7986-ax6000_dae.config"

extract_step() {
  ruby -ryaml -e '
    workflow = YAML.load_file(ARGV.fetch(0))
    steps = workflow.fetch("jobs").fetch("build").fetch("steps")
    step = steps.find { |entry| entry["name"] == "Load AX6000 upstream base config" }
    abort "workflow step not found" unless step
    print step.fetch("run")
  ' "$workflow"
}

step_script="$(extract_step)"

valid_case="$(mktemp -d)"
invalid_case="$(mktemp -d)"
trap 'rm -rf "$valid_case" "$invalid_case"' EXIT

mkdir -p "$valid_case/defconfig" "$invalid_case/defconfig"
cp "$fixture" "$valid_case/defconfig/mt7986-ax6000_dae.config"
grep -v '^CONFIG_TARGET_mediatek_mt7986=y$' "$fixture" \
  > "$invalid_case/defconfig/mt7986-ax6000_dae.config"

(cd "$valid_case" && bash -euo pipefail -c "$step_script")
grep -qx 'CONFIG_TARGET_mediatek_filogic=y' "$valid_case/.config"
! grep -qx 'CONFIG_TARGET_mediatek_mt7986=y' "$valid_case/.config"

if (cd "$invalid_case" && bash -euo pipefail -c "$step_script") \
  >"$invalid_case/output.log" 2>&1; then
  echo 'expected invalid MT7986 config to fail' >&2
  exit 1
fi

grep -q 'Upstream base config is missing: CONFIG_TARGET_mediatek_filogic=y' \
  "$invalid_case/output.log"

#!/usr/bin/env bash
# Each stage is also runnable from the checkout root on a Linux builder.
set -euo pipefail
stage=$1
cd firmware
jobs=$(nproc)
case "$stage" in
  sources) jobs=6; goal=download ;;
  tools) goal=tools/install ;;
  toolchain) goal=toolchain/install ;;
  firmware) goal=world ;;
  *) exit 2 ;;
esac
if ! make -j"$jobs" "$goal"; then
  echo "Retrying $goal serially, retaining completed targets"
  log="$RUNNER_TEMP/$stage.log"
  if ! make -j1 V=s "$goal" > "$log" 2>&1; then
    {
      echo "Stage: $stage, target: $goal"
      grep -aEi 'fatal error:|error:|no rule to make|no space left|killed process|undefined reference|patch failed|hunk .*failed|failed to build|cannot find|\*\*\* \[' "$log" | cut -c1-600 | tail -40 || true
      tail -n 50 "$log" | cut -c1-600
      df -h .
    } | tee ../provenance/failure.txt
    exit 1
  fi
  rm -f "$log"
fi
df -h .

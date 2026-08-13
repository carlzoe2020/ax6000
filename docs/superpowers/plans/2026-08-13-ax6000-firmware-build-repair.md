# AX6000 Firmware Build Repair Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Repair the AX6000 GitHub Actions workflow and verify that it produces the requested downloadable firmware Artifact.

**Architecture:** Keep the existing single GitHub Actions workflow and customization script. Correct upstream subtarget normalization and make the customizer's AX6000 selector match its single-profile mode, then use local behavior checks and the real GitHub Actions build as the authoritative integration test. Inspect and verify the uploaded Artifact before declaring completion.

**Tech Stack:** GitHub Actions YAML, Bash, ImmortalWrt/OpenWrt build system, GitHub CLI, GitHub Actions Artifact storage.

## Global Constraints

- Device: Redmi AX6000 (MT7986).
- Preserve the tested H-da `immortalwrt-110m` U-Boot Web flashing workflow; do not migrate BL2, FIP, or NAND layout.
- Source: `padavanonly/immortalwrt-mt798x-6.6`, branch `openwrt-24.10-6.6`.
- Firmware target: `xiaomi_redmi-router-ax6000-ubootmod`.
- Include base LuCI, MTK Wi-Fi management, OpenClash, arm64 Mihomo Core, and Argon as the default theme.
- Default LAN address: `192.168.6.1`.
- Default root password: empty, as explicitly requested.
- Exclude Docker, PassWall, SSR Plus, AdGuardHome, MosDNS, iStore, and Samba.
- Success requires a completed green workflow and a non-empty `Redmi-AX6000-ImmortalWrt-24.10-OpenClash-Argon-110M` Artifact.
- Do not describe a queued, running, or partially successful workflow as complete.

---

## File Map

- Modify `.github/workflows/build.yml`: correct and clarify the AX6000 upstream base-config validation; keep build, validation, collection, and upload stages unchanged.
- Create `tests/fixtures/upstream-openwrt/defconfig/mt7986-ax6000_dae.config`: minimal hand-checked upstream config fixture containing the three required target selections.
- Create `tests/test_load_base_config.sh`: parse the real workflow step from YAML, execute it against controlled config fixtures, and assert observable exit status and `.config` output.
- Modify `scripts/customize.sh`: keep its package and defaults ownership, but select AX6000 with the single-profile Kconfig symbol after disabling multi-profile mode.
- Create `tests/test_select_single_target.sh`: execute the actual target-selection prefix from the customizer and reject the invalid multi-profile device symbol combination.
- Preserve `README.md`: it already states the requested firmware specification.
- Use `docs/superpowers/specs/2026-08-13-ax6000-firmware-build-design.md` as the approved requirements source.

### Task 1: Reproduce and Repair Base-Config Validation

**Files:**
- Create: `tests/fixtures/upstream-openwrt/defconfig/mt7986-ax6000_dae.config`
- Create: `tests/test_load_base_config.sh`
- Modify: `.github/workflows/build.yml:69-78`
- Test: `tests/test_load_base_config.sh`

**Interfaces:**
- Consumes: upstream `defconfig/mt7986-ax6000_dae.config` from `openwrt-24.10-6.6`.
- Produces: `.config` containing `CONFIG_TARGET_mediatek=y`, `CONFIG_TARGET_mediatek_filogic=y`, and the AX6000 ubootmod device selection before `scripts/customize.sh` runs; the undefined legacy `CONFIG_TARGET_mediatek_mt7986=y` is removed.

- [ ] **Step 1: Write a behavior test for the real workflow step**

Create `tests/fixtures/upstream-openwrt/defconfig/mt7986-ax6000_dae.config` with this hand-checked fixture:

```text
CONFIG_TARGET_mediatek=y
CONFIG_TARGET_mediatek_mt7986=y
CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod=y
```

Create `tests/test_load_base_config.sh`:

```bash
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
```

The production mutation this test catches is failing to translate the upstream legacy MT7986 target into the current branch's real Filogic subtarget, which causes `make defconfig` to discard the AX6000 device selection.

- [ ] **Step 2: Run the behavior test and verify the current workflow fails it**

Run:

```bash
bash tests/test_load_base_config.sh
```

Expected before normalization exists: exit status 1 because the valid upstream fixture still contains the undefined legacy MT7986 target instead of the required Filogic target.

- [ ] **Step 3: Replace the silent validation block with the minimal explicit validation**

Replace lines 72-77 with:

```yaml
          BASE_CONFIG='defconfig/mt7986-ax6000_dae.config'
          echo "Using upstream base config: $BASE_CONFIG"

          if [ ! -s "$BASE_CONFIG" ]; then
            echo "::error::Missing or empty upstream base config: $BASE_CONFIG"
            exit 1
          fi

          cp "$BASE_CONFIG" .config

          # The upstream MT7986 defconfigs still use a legacy target symbol,
          # while this branch registers the MT798x boards under filogic.
          if grep -qx 'CONFIG_TARGET_mediatek_mt7986=y' .config; then
            sed '/^CONFIG_TARGET_mediatek_mt7986=y$/d' .config > .config.normalized
            mv .config.normalized .config
            if ! grep -qx 'CONFIG_TARGET_mediatek_filogic=y' .config; then
              echo 'CONFIG_TARGET_mediatek_filogic=y' >> .config
            fi
            echo 'Normalized legacy MT7986 target to mediatek/filogic.'
          fi

          for required_config in \
            'CONFIG_TARGET_mediatek=y' \
            'CONFIG_TARGET_mediatek_filogic=y' \
            'CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod=y'; do
            if ! grep -qx "$required_config" .config; then
              echo "::error::Upstream base config is missing: $required_config"
              exit 1
            fi
          done
```

Do not change the source repository, branch, customize step, compile command, target collection pattern, or Artifact name.

- [ ] **Step 4: Run the behavior test and verify it now passes**

Run:

```bash
bash tests/test_load_base_config.sh
```

Expected: the valid legacy fixture is normalized and creates `.config` with Filogic selected; the invalid fixture fails with the exact missing-Filogic diagnostic; the test exits 0.

- [ ] **Step 5: Review the focused diff**

Run:

```bash
git diff -- .github/workflows/build.yml tests/
git diff --check
```

Expected: only the base-config validation block, behavioral test, and fixture change; `git diff --check` prints nothing.

### Task 2: Select AX6000 in Single-Profile Mode

**Files:**
- Modify: `scripts/customize.sh`
- Modify: `.github/workflows/build.yml`
- Create: `tests/test_select_single_target.sh`
- Update: `docs/superpowers/specs/2026-08-13-ax6000-firmware-build-design.md`

**Interfaces:**
- Consumes: a normalized Filogic `.config` that still contains the upstream multi-profile device selections.
- Produces: a single-profile `.config` with only `CONFIG_TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod=y` active.

- [ ] **Step 1: Add a failing behavior test for target selection**

Create `tests/test_select_single_target.sh`. Extract and run the real target-selection prefix from `scripts/customize.sh` against a fixture containing `TARGET_MULTI_PROFILE`, `TARGET_PER_DEVICE_ROOTFS`, and several active `TARGET_DEVICE_*` selections. Assert that the single-profile AX6000 ubootmod symbol exists and that the multi-profile switches and active `TARGET_DEVICE_*` symbols do not.

Run:

```bash
bash tests/test_select_single_target.sh
```

Expected before the production fix: exit status 1 because the customizer disables multi-profile mode but leaves the AX6000 selection under the invalid `TARGET_DEVICE_*` namespace.

- [ ] **Step 2: Switch the customizer to the single-profile Kconfig symbol**

In `scripts/customize.sh`:

- make `config_set` and `config_unset` portable by writing through a same-directory `mktemp` file and `mv`;
- unset `TARGET_MULTI_PROFILE` and `TARGET_PER_DEVICE_ROOTFS`;
- clear the upstream `TARGET_DEVICE_mediatek_filogic_DEVICE_*` selections;
- set `TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod`;
- update the diagnostic grep to report both single- and multi-profile forms.

Update the workflow's final required-config check to require the single-profile AX6000 symbol and emit an explicit error naming any missing configuration.

- [ ] **Step 3: Run the single-profile behavior test**

Run:

```bash
bash tests/test_select_single_target.sh
```

Expected: exit status 0; only the single-profile AX6000 ubootmod selector remains active.

### Task 3: Validate Workflow and Firmware Requirements Locally

**Files:**
- Verify: `.github/workflows/build.yml`
- Verify: `scripts/customize.sh`
- Verify: `README.md`

**Interfaces:**
- Consumes: the repaired workflow and existing customization script.
- Produces: local evidence that syntax and all user-visible firmware requirements remain represented before a six-hour cloud build is triggered.

- [ ] **Step 1: Parse the workflow YAML**

Run:

```bash
ruby -e 'require "yaml"; YAML.load_file(".github/workflows/build.yml"); puts "workflow YAML parsed"'
```

Expected: prints `workflow YAML parsed` and exits 0.

- [ ] **Step 2: Check Bash syntax**

Run:

```bash
bash -n scripts/customize.sh
bash -n tests/test_load_base_config.sh
bash -n tests/test_select_single_target.sh
bash tests/test_load_base_config.sh
bash tests/test_select_single_target.sh
```

Expected: all commands exit 0; the `bash -n` checks have no output, while the behavior tests may print their normal configuration diagnostics.

- [ ] **Step 3: Verify required firmware configuration is still present**

Run:

```bash
bash -euo pipefail -c '
  grep -q "openwrt-24.10-6.6" .github/workflows/build.yml
  grep -q "xiaomi_redmi-router-ax6000-ubootmod" .github/workflows/build.yml
  grep -q "PACKAGE_luci-app-openclash" scripts/customize.sh
  grep -q "PACKAGE_luci-theme-argon" scripts/customize.sh
  grep -q "files/etc/openclash/core/clash_meta" .github/workflows/build.yml
  grep -q "192.168.6.1" scripts/customize.sh
  grep -q "root::" .github/workflows/build.yml
  grep -q "Redmi-AX6000-ImmortalWrt-24.10-OpenClash-Argon-110M" .github/workflows/build.yml
'
```

Expected: exit status 0.

- [ ] **Step 4: Verify excluded application selections remain disabled**

Run:

```bash
bash -euo pipefail -c '
  grep -q "PACKAGE_luci-app-passwall" scripts/customize.sh
  grep -q "PACKAGE_luci-app-ssr-plus" scripts/customize.sh
  grep -q "PACKAGE_luci-app-adguardhome" scripts/customize.sh
  grep -q "PACKAGE_luci-app-mosdns" scripts/customize.sh
  grep -q "PACKAGE_dockerd" scripts/customize.sh
  grep -q "PACKAGE_luci-app-istorex" scripts/customize.sh
'
```

Expected: exit status 0; these keys are passed to `config_unset` in the explicit exclusion loop.

### Task 4: Commit and Push the Focused Fix

**Files:**
- Commit: `.github/workflows/build.yml`
- Commit: `tests/fixtures/upstream-openwrt/defconfig/mt7986-ax6000_dae.config`
- Commit: `tests/test_load_base_config.sh`
- Commit: `scripts/customize.sh`
- Commit: `tests/test_select_single_target.sh`
- Commit: `docs/superpowers/specs/2026-08-13-ax6000-firmware-build-design.md`
- Commit: `docs/superpowers/plans/2026-08-13-ax6000-firmware-build-repair.md`

**Interfaces:**
- Consumes: locally validated changes on `main`.
- Produces: a pushed `main` commit that triggers the `Build Redmi AX6000 110M` workflow through its path filter.

- [ ] **Step 1: Confirm commit scope**

Run:

```bash
git status --short
git diff --stat HEAD
git diff --check HEAD
```

Expected: only the workflow fix, customizer fix, both behavior tests and fixture, design update, and this implementation plan are in scope; no whitespace errors.

- [ ] **Step 2: Commit the workflow repair and plan**

Run:

```bash
git add .github/workflows/build.yml \
  scripts/customize.sh \
  tests/fixtures/upstream-openwrt/defconfig/mt7986-ax6000_dae.config \
  tests/test_load_base_config.sh \
  tests/test_select_single_target.sh \
  docs/superpowers/specs/2026-08-13-ax6000-firmware-build-design.md \
  docs/superpowers/plans/2026-08-13-ax6000-firmware-build-repair.md
git commit -m "fix: select AX6000 single profile"
```

Expected: one new commit containing the focused single-profile correction, its behavior test, and documentation updates.

- [ ] **Step 3: Push `main`**

Run:

```bash
git push origin main
```

Expected: both the approved design commit and workflow-fix commit are pushed. The workflow starts because `.github/workflows/build.yml` changed.

### Task 5: Monitor GitHub Actions and Diagnose Only from Real Logs

**Files:**
- Read remotely: GitHub Actions run, jobs, steps, and logs.
- Modify no files unless a new failure provides a proven new root cause.

**Interfaces:**
- Consumes: the workflow run triggered by Task 4.
- Produces: either a successful run ID or a complete first-failure log that supports a new single-hypothesis repair cycle.

- [ ] **Step 1: Resolve the newly triggered run**

Run:

```bash
PUSHED_SHA="$(git rev-parse HEAD)"
RUN_ID="$(gh run list \
  --repo carlzoe2020/ax6000 \
  --workflow build.yml \
  --branch main \
  --limit 10 \
  --json databaseId,headSha \
  --jq ".[] | select(.headSha == \"$PUSHED_SHA\") | .databaseId" \
  | head -n1)"
test -n "$RUN_ID"
echo "Tracking run: $RUN_ID"
```

Expected: the newest run uses the just-pushed head SHA and is queued or in progress.

- [ ] **Step 2: Watch the exact run to completion**

Run with the run ID returned in Step 1:

```bash
gh run watch "$RUN_ID" --repo carlzoe2020/ax6000 --exit-status
```

Expected on success: exit status 0 and every required step completes successfully.

If it exits nonzero, run both commands before making any change:

```bash
gh run view "$RUN_ID" --repo carlzoe2020/ax6000 --json status,conclusion,url,headSha,jobs
gh run view "$RUN_ID" --repo carlzoe2020/ax6000 --log-failed
```

Record the first failing step, its exact command, stderr, and exit code. Form one explicit root-cause hypothesis and add a new focused task to this plan before changing code; do not combine unrelated fixes.

### Task 6: Download and Verify the Firmware Artifact

**Files:**
- Download temporarily: `/tmp/ax6000-firmware-$RUN_ID/`
- Do not add generated firmware or artifacts to Git.

**Interfaces:**
- Consumes: a successful run ID from Task 5.
- Produces: verified firmware filenames, non-zero sizes, metadata, and SHA-256 checksums for handoff.

- [ ] **Step 1: Inspect Artifact metadata**

Run:

```bash
gh api "repos/carlzoe2020/ax6000/actions/runs/$RUN_ID/artifacts" \
  --jq '.artifacts[] | [.name, .expired, .size_in_bytes, .archive_download_url] | @tsv'
```

Expected: exactly one non-expired Artifact named `Redmi-AX6000-ImmortalWrt-24.10-OpenClash-Argon-110M` with `size_in_bytes` greater than zero.

- [ ] **Step 2: Download the Artifact into a run-specific temporary directory**

Run:

```bash
ARTIFACT_DIR="/tmp/ax6000-firmware-$RUN_ID"
mkdir -p "$ARTIFACT_DIR"
gh run download "$RUN_ID" \
  --repo carlzoe2020/ax6000 \
  --name Redmi-AX6000-ImmortalWrt-24.10-OpenClash-Argon-110M \
  --dir "$ARTIFACT_DIR"
```

Expected: download succeeds without overwriting repository files.

- [ ] **Step 3: Verify required output files and checksums**

Run:

```bash
find "$ARTIFACT_DIR" -maxdepth 1 -type f -print
test -s "$ARTIFACT_DIR/build.config"
test -s "$ARTIFACT_DIR/build-info.txt"
test -s "$ARTIFACT_DIR/sha256sums"
find "$ARTIFACT_DIR" -maxdepth 1 -type f \
  \( -name "*xiaomi_redmi-router-ax6000-ubootmod*.bin" -o -name "*xiaomi_redmi-router-ax6000-ubootmod*.itb" \) \
  -size +0c | grep -q .
(cd "$ARTIFACT_DIR" && shasum -a 256 -c sha256sums)
```

Expected: all metadata files are non-empty, at least one non-empty AX6000 ubootmod firmware image exists, and every checksum reports `OK`.

- [ ] **Step 4: Report the verified deliverable and security caveat**

Report:

- Successful workflow run ID and URL.
- Exact firmware filename and byte size.
- Artifact name and retention period.
- Confirmation that `build.config`, `build-info.txt`, and `sha256sums` were verified.
- Reminder that this image targets the already tested H-da `immortalwrt-110m` workflow and is not a BL2/FIP/layout migration image.
- Reminder to set a unique root password immediately after deployment and never expose passwordless LuCI/SSH to the public Internet.

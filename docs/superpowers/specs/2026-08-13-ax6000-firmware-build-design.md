# Redmi AX6000 110M 固件编译修复设计

## 目标

修复 `carlzoe2020/ax6000` 的 GitHub Actions 构建，直到工作流完整成功，并生成可下载的 `Redmi-AX6000-ImmortalWrt-24.10-OpenClash-Argon-110M` Artifact。

最终固件用于用户已实机验证的 H 大 `immortalwrt-110m` U-Boot Web 刷写流程。本任务不迁移到 OpenWrt 官方 U-Boot layout，也不重写 BL2、FIP 或 NAND 分区。

## 已确认的固件规格

- 设备：Redmi AX6000（MT7986）。
- U-Boot 使用场景：H 大 `immortalwrt-110m`，110 MB UBI 大分区。
- 固件设备目标：`xiaomi_redmi-router-ax6000-ubootmod`；该目标的 24.10 固件已由用户在现有 110M U-Boot 上实机刷写并正常运行。
- 源码：`padavanonly/immortalwrt-mt798x-6.6`。
- 分支：`openwrt-24.10-6.6`。
- 系统路线：ImmortalWrt 24.10 / Linux 6.6。
- 保留基础 LuCI 和 MTK Wi-Fi 管理。
- 集成 OpenClash，并预置适用于 arm64 的 Mihomo Core。
- 使用 Argon 作为默认 LuCI 主题。
- 默认 LAN 管理地址：`192.168.6.1`。
- root 默认空密码。
- 不预装 Docker、PassWall、SSR Plus、AdGuardHome、MosDNS、iStore、Samba 等额外服务。

## 当前故障与根因

失败的 GitHub Actions run 是 `31567703974`，重跑后的 job 是 `94045622343`。失败步骤为 `Load AX6000 upstream base config`。

工作流成功找到并复制了 `defconfig/mt7986-ax6000_dae.config`。该上游配置使用了遗留符号：

```text
CONFIG_TARGET_mediatek_mt7986=y
```

但同一分支的 `target/linux/mediatek/Makefile` 注册的 MT798x 子目标实际是：

```text
CONFIG_TARGET_mediatek_filogic=y
```

第一次失败时，工作流的静默 `grep -q` 检查到了这处不一致并返回 1。首轮修复曾直接接受遗留 `mt7986` 符号，使基础加载步骤通过，但真实云端 run `31675112008` 随后证明 `make defconfig` 会丢弃该无定义符号。第二轮 run `31676179693` 证明 Filogic 正规化有效：基础加载步骤通过；同时暴露了后续独立问题——定制脚本关闭 `TARGET_MULTI_PROFILE` 后仍写入只在多设备模式下有效的 `TARGET_DEVICE_...` 设备符号，导致它被 `make defconfig` 丢弃。单设备模式必须使用不带 `TARGET_DEVICE_` 前缀的 `CONFIG_TARGET_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod=y`。

## 修复设计

修复基础配置加载，并使定制阶段使用与单设备模式一致的 Kconfig 设备选择：

1. 保留 `defconfig/mt7986-ax6000_dae.config` 作为上游基础配置。
2. 复制配置后，如果存在遗留的 `CONFIG_TARGET_mediatek_mt7986=y`，将其正规化为当前源码实际定义的 `CONFIG_TARGET_mediatek_filogic=y`。
3. 校验 `CONFIG_TARGET_mediatek=y` 和 `CONFIG_TARGET_mediatek_filogic=y`。
4. 在定制前校验基础配置确实包含 `CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-ubootmod=y`。
5. 为文件缺失和配置不匹配添加明确错误信息，使后续日志直接指出失败条件。
6. `scripts/customize.sh` 关闭多设备与每设备 rootfs 模式，清除原多设备选择，并设置单设备 AX6000 ubootmod 符号；最终验证检查该单设备符号。

不在这次修复中更换源码仓库、系统版本、设备 target、U-Boot 路线或插件清单。

## 构建数据流

1. GitHub Actions 检出构建仓库并准备 Ubuntu 24.04 环境。
2. 克隆上游 24.10/6.6 源码并安装 feeds。
3. 复制 AX6000 DAE 基础配置，执行目标与设备校验。
4. 运行 `scripts/customize.sh`：只选择 AX6000 ubootmod、加入 OpenClash/Mihomo/Argon、设置 LAN 地址和 root 空密码、移除不需要的应用。
5. 运行配置验证和 `make download`。
6. 先并行编译；失败时用单线程详细日志重试，以暴露真实编译错误。
7. 只收集匹配 AX6000 ubootmod 的 `.bin` 或 `.itb` 镜像，同时保存构建配置、构建信息和 SHA-256 校验文件。
8. 上传 Artifact，至少存在一个固件镜像才允许任务成功。

## 错误处理与迭代原则

- 每次只针对当前日志中已证明的单一根因做最小修改。
- 如果基础配置阶段通过但后续失败，读取新 job 的完整日志后再修改，不预先猜测多个问题。
- 编译阶段保留并行失败后单线程 `V=s` 的诊断路径。
- Artifact 收集阶段验证镜像数量，避免工作流“绿色”但没有可刷固件。
- 不把工作流启动、排队或部分步骤成功表述为编译完成。

## 验证与完成标准

本地验证：

- 工作流 YAML 可以被解析。
- `scripts/customize.sh` 通过 Bash 语法检查。
- 基础配置加载会把上游 `mt7986-ax6000_dae.config` 的遗留 MT7986 子目标正规化为当前源码定义的 Filogic 子目标。
- 单设备选择测试确认定制脚本不会同时关闭多设备模式并保留失效的 `TARGET_DEVICE_...` 选择。
- 工作流仍校验 OpenClash、Argon、dnsmasq-full、Mihomo、LAN 地址、root 空密码和排除插件。

云端验收：

- GitHub Actions `Build Redmi AX6000 110M` 的全部步骤成功。
- Artifact 名称为 `Redmi-AX6000-ImmortalWrt-24.10-OpenClash-Argon-110M`。
- Artifact 中至少包含一个匹配 `xiaomi_redmi-router-ax6000-ubootmod` 的 `.bin` 或 `.itb` 固件。
- Artifact 同时包含 `build.config`、`build-info.txt` 和 `sha256sums`。

只有满足以上云端验收条件，任务才算完成。

## 安全说明

root 空密码是用户明确要求的批量刷机规格，但会降低设备初始安全性。固件仍按该要求构建；交付时必须明确提醒设备部署后尽快设置独立密码，且不要在未设置密码时把管理界面或 SSH 暴露到公网。

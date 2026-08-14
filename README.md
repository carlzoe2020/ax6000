# Redmi AX6000 ImmortalWrt 23.05.7 云编译

这个仓库使用 GitHub Actions 编译官方 ImmortalWrt `v23.05.7`，目标设备是 Redmi AX6000 的 **custom U-Boot layout**。

## 固件规格

- 官方源码：`immortalwrt/immortalwrt`，固定 tag `v23.05.7`
- 设备目标：`mediatek/filogic/xiaomi_redmi-router-ax6000`
- 分区布局：custom U-Boot layout
- 不生成、不收集 `stock` 或 `ubootmod` 布局固件
- Firewall4/nftables
- OpenClash（ImmortalWrt 23.05 feed 的兼容版本）
- 预置 ARM64 Mihomo core
- Argon 主题和 Argon 设置页，默认紫色主题
- 默认管理地址：`192.168.6.1`
- 默认用户名：`root`
- 默认密码：空
- 不预装 Docker、PassWall、SSR Plus、AdGuardHome、MosDNS 或 iStore

## 运行云编译

打开仓库的 **Actions** 页面，选择 `Build Redmi AX6000 ImmortalWrt 23.05.7`，点击 **Run workflow**。修改并推送工作流或 `scripts/` 目录也会自动触发构建。

构建成功后下载 Artifact：

`Redmi-AX6000-ImmortalWrt-23.05.7-Custom-Uboot-OpenClash-Argon`

Artifact 应包含：

- `immortalwrt-23.05.7-mediatek-filogic-xiaomi_redmi-router-ax6000-squashfs-factory.bin`
- `immortalwrt-23.05.7-mediatek-filogic-xiaomi_redmi-router-ax6000-squashfs-sysupgrade.bin`
- `build.config`
- `build-info.txt`
- `sha256sums`

刷机前必须再次确认文件名中没有 `stock` 或 `ubootmod`。空密码仅用于首次配置，设备上线后请立即设置独立密码，并且不要把 LuCI 或 SSH 暴露到公网。

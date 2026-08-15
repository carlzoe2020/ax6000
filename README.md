# Redmi AX6000 ImmortalWrt 云编译

这个仓库保留两套相互独立的 Redmi AX6000 固件构建。它们使用不同源码、目标和分区布局，刷写前必须按当前 U-Boot 选择，不能仅凭系统版本互换。

## ImmortalWrt 24.10-6.6：H 大 110M

- 工作流：`Build Redmi AX6000 ImmortalWrt 24.10-6.6 H-da 110M`
- 源码：`padavanonly/immortalwrt-mt798x-6.6`
- 分支：`openwrt-24.10-6.6`
- 设备目标：`xiaomi_redmi-router-ax6000-ubootmod`
- 布局：H 大 `immortalwrt-110m`，UBI 为 `0x600000 + 0x6e00000`
- 固件格式：`squashfs-sysupgrade.bin`
- Artifact：`Redmi-AX6000-ImmortalWrt-24.10-6.6-Hanwckf-110M-OpenClash-Argon`

Artifact 中必须存在且只存在一个固件：

`*xiaomi_redmi-router-ax6000-ubootmod-squashfs-sysupgrade.bin`

这个文件虽然带 `ubootmod`，但对应的是上述第三方 H 大 110M 布局，不是官方 ImmortalWrt 24.10/25.12 的 FIT/`sysupgrade.itb` 布局。

## ImmortalWrt 23.05.7：custom U-Boot

- 工作流：`Build Redmi AX6000 ImmortalWrt 23.05.7`
- 官方源码：`immortalwrt/immortalwrt`，固定 tag `v23.05.7`
- 设备目标：`xiaomi_redmi-router-ax6000`，文件名没有 `stock` 或 `ubootmod`
- 布局：custom U-Boot layout
- 固件格式：`squashfs-factory.bin` 和 `squashfs-sysupgrade.bin`
- Artifact：`Redmi-AX6000-ImmortalWrt-23.05.7-Custom-Uboot-OpenClash-Argon`

## 两套固件的共同定制

- Firewall4/nftables
- OpenClash
- 预置 ARM64 Mihomo core
- Argon 主题和 Argon 设置页
- 默认紫色：`#5e72e4`；深色紫色：`#483d8b`
- 默认管理地址：`192.168.6.1/24`
- 默认用户名：`root`
- 初始密码：空
- 不预装 Docker、PassWall、SSR Plus、AdGuardHome、MosDNS 或 iStore

## 运行云编译

打开仓库的 **Actions** 页面，按布局选择对应工作流，然后点击 **Run workflow**。修改各自工作流或定制脚本时也会触发对应构建。

构建完成后下载对应 Artifact，并在刷写前执行：

```sh
sha256sum -c sha256sums
```

所有文件都必须显示 `OK`。还要再次核对完整文件名、当前 U-Boot 和分区布局。

## 安全说明

GitHub Actions 编译成功只能证明源码编译、产物筛选和校验通过，不能证明路由器已经实机启动。错误布局有可能被 U-Boot 接受并写入错误分区，而不只是提示“无法刷入”。不要强制刷写被系统拒绝的固件，也不要把 H 大 110M `.bin` 用于官方 OpenWrt U-Boot layout。

空密码只用于首次配置。设备上线后应立即设置独立密码，且在设置密码前不得把 LuCI 或 SSH 暴露到公网。

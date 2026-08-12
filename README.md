# AX6000 ImmortalWrt 110M Build

面向 Redmi AX6000 + H 大 `immortalwrt-110m` U-Boot 的精简固件构建。

目标规格：

- 源码：`padavanonly/immortalwrt-mt798x-6.6`
- 分支：`openwrt-24.10-6.6`
- 设备：Redmi AX6000
- U-Boot：H 大 `immortalwrt-110m`
- LuCI + OpenClash
- 预置 Mihomo Core
- 默认 Argon 主题
- LAN：`192.168.6.1`
- root：空密码
- 不预装 Docker / PassWall / SSR Plus / AdGuardHome / MosDNS / iStore

GitHub Actions 会自动构建，并把最终固件作为 Artifact 上传。

> 注意：先用测试机验证，再批量刷客户设备。仅使用与 H 大 `immortalwrt-110m` 分区方案匹配的镜像。

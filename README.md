# Redmi AX6000 (RB06) · ImmortalWrt 25.12.2 Argon Lite

本仓库只维护 **110 MiB 单 UBI 分区** 的定制固件。基于 ImmortalWrt v25.12.2，移植 MTK 闭源无线驱动，含中文 LuCI 和 Argon。管理地址为 `192.168.6.1`。

**适用范围** 仅限已确认使用 `immortalwrt-110m` 的第三方引导环境。UBI 起始地址为 `0x600000`，长度为 `0x6e00000`。禁止从小米原厂管理界面、default 布局或官方 OpenWrt U-Boot 布局直接刷写。

## 云编译

打开 [RB06 25.12.2 MTK 110M Argon Lite](https://github.com/carlzoe2020/ax6000/actions/workflows/rb06-2512.yml)，选择 **Run workflow**，分支选 `main`。推送到主分支的构建脚本和工作流变更也会触发构建。私有仓库构建会使用账户的 Actions 计算额度。

成功后下载 `RB06-25.12.2-MTK-110M-Argon-Lite`，解压并在该目录执行 `sha256sum -c sha256sums`。固件名以 `xiaomi_redmi-router-ax6000-110m-squashfs-sysupgrade.bin` 结尾。只有通过镜像检查的构建才会上传固件，检查不涵盖实机启动和无线测试。

## 自行安装插件

不预装 OpenClash、Mihomo、honk 或 doona。保留内核 BTF 和网络命名空间。需要额外内核模块时，按需使用同一次构建的 `RB06-25.12.2-110M-optional-kmods`，不要混装官方内核模块。

[详细配置与使用说明](rb06-2512/README.md)

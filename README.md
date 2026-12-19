# Redmi AX6000 RB06 · ImmortalWrt 25.12.2

[启动构建或查看进度](https://github.com/carlzoe2020/ax6000/actions/workflows/rb06-2512.yml) · [构建与缓存说明](rb06-2512/README.md)

这套定制固件面向 Redmi AX6000（RB06）第三方 U-Boot 的 `immortalwrt-110m` 布局。采用 MTK 闭源无线驱动和 Argon 中文界面。预装 OpenClash、Mihomo、honk 和内嵌的 doona。两个代理服务首次初始化时均关闭，建议每次只启用一个。管理地址为 `192.168.6.1`。

**刷机前请核对实际分区。** 仅适用于 NMBM、单个 UBI、起始地址 `0x600000`、长度 `0x6e00000`。不能通过小米原厂后台刷入，也不能用于 default 或官方 OpenWrt U-Boot layout。固件不包含 U-Boot。请先备份原厂分区并确认恢复方法。

在 Actions 中选择 **Run workflow**，分支选择 `main`。只有通过静态检查才会上传固件，实机启动和无线性能仍需单独测试。

| 下载项 | 用途 |
| --- | --- |
| RB06-25.12.2-MTK-110M-Argon-OpenClash-honk | 正式编译产物，解压后核对 sha256sums 和唯一的 sysupgrade.bin |
| RB06-25.12.2-110M-ImageBuilder | Linux x86_64 重打包工具和自定义文件，不可刷入 |
| RB06-25.12.2-110M-kmods | 同一次构建生成的内核模块，按需安装 |
| RB06-diagnostics | 失败时的诊断资料，不含可刷固件 |

请勿把管理密码、订阅或节点信息提交到公开仓库。首次开机请离线设置密码。更新内核、代理程序和规则库前检查可写空间。

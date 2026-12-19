# Redmi AX6000 RB06 · ImmortalWrt 25.12.2 定制构建

仅面向第三方 U-Boot 的 immortalwrt-110m 布局。NMBM，单个 ubi，偏移 0x600000，长度 0x6e00000。产物为 xiaomi_redmi-router-ax6000-110m-squashfs-sysupgrade.bin 后缀的 tar 格式固件，不含引导程序。禁止在小米原厂后台、default 布局、OpenWrt 官方 ubootmod 布局直接刷入。当前原厂设备须先另行确认引导程序来源、恢复方式、原厂分区备份与实际布局，不要强刷。

## 构建内容

* 以 ImmortalWrt v25.12.2 (4fc16f29) 和该版锁定的 feeds 为基础。移植 chasey-dev/immortalwrt-mt798x-rebase 的 6b6cb497 版内核补丁栈和 MTK 无线驱动，属于定制系统。不要混装官方内核模块。
* 依据实际 U-Boot 分区和 stock 设备树生成独立机型。参考 https://github.com/lingganwu/RedMi-AX6000/tree/closed-driver-25.12 的 110M 配置，不导入其私人设置。
* Argon，MTK WiFi，OpenClash + 构建时取最新稳定版 Mihomo，honk v0.1.0-beta.7 ARM64 musl full + doona + LuCI。记录下载资产及摘要。honk 为实验性软件。
* 通过 Actions 中 RB06 25.12.2 工作流构建。只保留通过检查的固件和校验信息，不自动发布或刷写。下载后解压，在解压目录运行 sha256sum -c sha256sums。编译与静态检查通过也不能保证实机能启动。

## 首次配置

有线连接，管理地址 192.168.6.1。先离线设定管理密码与 Wi-Fi 密码，再接入外网。未预填管理密码、宽带账号或订阅。代理默认关闭，按需仅启用一个。honk 需要内核 BTF，启动前确认 /sys/kernel/btf/vmlinux 存在。核对 LAN 接口和 DNS，测试时关闭可能绕过代理的硬件流量加速。为订阅、规则库和日志保留空间。

源码 https://github.com/immortalwrt/immortalwrt/tree/v25.12.2 · https://github.com/chasey-dev/immortalwrt-mt798x-rebase · https://github.com/daeuniverse/openwrt-packages · https://github.com/daeuniverse/honk

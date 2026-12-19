# RB06 110M 构建与复用

## 适用范围

本项目从 ImmortalWrt v25.12.2 和该版锁定的软件源出发，移植 chasey-dev 的 MTK 6.12 补丁及驱动，生成第三方 `immortalwrt-110m` 布局专用机型。不能使用小米原厂后台、default 分区或官方 ubootmod 布局直接刷写。不要强制跳过校验，也不要混装其他内核的 kmod。

镜像内置 MTK WiFi、Argon、OpenClash 和 ARM64 Mihomo 稳定版、honk v0.1.0-beta.7 full、doona 和 honk LuCI。两个代理默认关闭，配置后按需启用一个。honk 为预发布软件。构建保存两份 ARM64 资产的下载地址和校验值。没有预填订阅、密码或拨号设置。

## 失败后重试

在 GitHub Actions 打开失败的运行记录并查看失败步骤。修复代码后推送到 main，使用最新提交构建。若为临时网络错误且代码不变，可点 Re-run failed jobs。修改主分支的工作流或 rb06-2512 目录会自动启动构建。

- 下载完成即保存 dl。相同下载配置命中原缓存，其他配置可以复用已有源包，缺失部分仍会下载。
- 工具链安装后独立保存 host 和 toolchain 构建目录及安装目录。按源码提交、编译选项、主机 GCC 和路径匹配，匹配时跳过两步单独构建。最终 make 仍会检查依赖。
- Ccache 容量限制为 1200M，编译失败后也尝试保存。取消任务、超时、运行器故障和缓存被淘汰都可能影响复用。每轮仅维护本仓库 main 分支的 rb06-v1 缓存，每类保留最近使用的两份。手动清缓存可在 Actions → Caches 中按该前缀选择。
- 先尝试与软件源版本匹配的官方 Rust 工具链和 musl 目标。若不可用则回退到源码编译，并关闭过期的 CI LLVM 下载。失败时保留串行重试的关键报错和磁盘用量。
- 编译缓存不支持在失败的代码行直接续跑。工作流检查镜像内的两个程序、服务、内核配置、设备树和 96 MiB 大小上限，不代表实机可写空间或启动测试。请核对 sha256sums，实机使用 df -h /overlay 检查剩余容量。

## 用 ImageBuilder 调整配置

在 Linux x86_64 下解压 ImageBuilder 下载项。先运行以下命令核对文件并检查可选机型。

```sh
sha256sum -c sha256sums
tar --zstd -xf ./*-imagebuilder-*.tar.zst
tar -xzf overlay.tar.gz
cd ./*-imagebuilder-*.Linux-x86_64/
make info
```

根据 make info 和 profile.manifest（若有）核对默认包及要保留的 MTK 驱动、LuCI 和插件。通过 `make image PROFILE=xiaomi_redmi-router-ax6000-110m FILES="../files" PACKAGES="..."` 重打包时，请先将省略号替换为核对过的软件包列表。files 含 Mihomo 和首次启动设置，移除对应插件时也要同步修改它们。只适合已有二进制包或默认设置调整。更改内核、驱动或分区需要完整构建。

[ImmortalWrt](https://github.com/immortalwrt/immortalwrt/tree/v25.12.2) · [MTK 移植](https://github.com/chasey-dev/immortalwrt-mt798x-rebase) · [110M 适配参考](https://github.com/lingganwu/RedMi-AX6000/tree/closed-driver-25.12) · [honk](https://github.com/daeuniverse/honk) · [OpenWrt 软件包](https://github.com/daeuniverse/openwrt-packages)

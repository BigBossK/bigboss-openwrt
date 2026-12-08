## BigBoss-OpenWrt

自用 OpenWrt 云编译仓库，基于 GitHub Actions 自动构建 **X86_64（Unraid 主路由）** 与 **红米 AX6（主路由 / 旁路由 AP 双模式）** 固件。

### 固件下载

* 前往本项目 **[Releases 页面](https://github.com/BigBossK/bigboss-openwrt/releases)** 下载对应设备与模式的最新固件（均附带 `.sha256` 校验文件）。

### 支持设备与源码

* **X86_64 主路由**（`Build_x86_openwrt.yml`）
  * 源码：[openwrt/openwrt (`openwrt-25.12`)](https://github.com/openwrt/openwrt/tree/openwrt-25.12)
  * 镜像格式：`squashfs-combined-efi.img.gz`（UEFI/OVMF，64 MB 内核 + 512 MB RootFS）
  * 特性：纯 `firewall4` (`nftables`) 架构、内置 Intel I226-V (`kmod-igc`) 等主流有线网卡驱动、`qemu-ga`、`irqbalance`、BBR 与高并发连接追踪调优。
  * 预装插件：OpenClash（预置 Meta/mihomo 内核与规则库）、AdGuard Home（内置核心）、SmartDNS、ttyd、frpc、nlbwmon、WOL、FileManager、Argon 主题、iStore、QuickStart、Lucky（DDNS/STUN/反代/自动证书）、WireGuard、SQM、Watchcat、Collectd 图表监控、PowerOff 及常用网络排障工具。

* **红米 AX6（ImmortalWrt NSS 版）**（`Build_Ax6_imm.yml`）
  * 源码：[VIKINGYFY/immortalwrt (`main`)](https://github.com/VIKINGYFY/immortalwrt/tree/main)
  * 同时输出原厂分区（`-stock-`）与扩容大分区固件，支持在手动触发时选择构建 **主路由 (`main`)** / **旁路由 AP (`bypass`)** 或全部构建。
  * 特性：高通 IPQ807x + NSS 硬件加速、纯 `firewall4` (`nftables`)、Wi-Fi 6 与 802.11r/k/v 漫游支持。

* **红米 AX6（LEDE NSS 版）**（`Build_ipq807x_ax6.yml`）
  * 源码：[coolsnowwolf/lede (`master`)](https://github.com/coolsnowwolf/lede/tree/master)
  * 同样支持 **主路由 (`main`)** 与 **旁路由 AP (`bypass`)** 双模式构建，启用 IPQ807x NSS 硬件加速并移除冲突加速模块。

![png](./preview.png)

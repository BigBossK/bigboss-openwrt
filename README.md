## BigBoss-OpenWrt (X86_64 Unraid 主路由)

基于官方 [OpenWrt 25.12](https://github.com/openwrt/openwrt/tree/openwrt-25.12) 构建的 X86_64 主路由固件，针对 **Unraid KVM 虚拟机 + 直通 Intel I226-V 网卡** 深度优化。

```text
分区规格：64 MB 内核分区 + 1024 MB RootFS（SquashFS + UEFI/OVMF）
```

### 固件下载

* 在本项目 Releases 页面 **[下载最新固件](https://github.com/BigBossK/bigboss-openwrt/releases)**（`squashfs-combined-efi.img.gz`，附带 `.sha256` 校验文件）。

### 预装插件与核心特性

* **核心必装（11 款）**：OpenClash（预置 Meta/mihomo 内核与 GeoIP/GeoSite 规则）、AdGuard Home（内置核心并自动对齐路径）、SmartDNS、ttyd、frpc、nlbwmon、WOL、FileManager、Argon 主题、iStore、QuickStart。
* **进阶神器**：Lucky（DDNS + STUN 穿透 + 反向代理 + 自动 HTTPS，替代传统 DDNS）、WireGuard（内核级异地回家 VPN）、SQM（CAKE 防缓冲膨胀流控）、Watchcat（断网自动重拨守护）、Collectd 图表监控（`luci-app-statistics`）、PowerOff 及 `ethtool-full`/`tcpdump`/`mtr`/`dig`/`iperf3`/`htop`。
* **纯 `nftables` 架构**：彻底剔除旧版 `iptables` 兼容包与冲突源，采用纯 `firewall4` + `dnsmasq-full`（`nftset`）+ `miniupnpd-nftables`。
* **Unraid 与 2.5G 网卡优化**：内置 Intel I226-V（`kmod-igc`）等主流有线驱动、`qemu-ga`（支持宿主机优雅关机与 IP 上报）、`irqbalance`（多核中断均衡），并默认开启 BBR 与 131072 连接追踪表调优。

![png](./preview.png)

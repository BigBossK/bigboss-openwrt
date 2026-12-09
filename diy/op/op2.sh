#!/bin/bash
#=================================================
# OpenWrt 25.12 X86 Unraid 主路由定制脚本
#=================================================

# 1. 安全补充汉化（先判重，避免 msgfmt 报 duplicate message）
BASE_PO="feeds/luci/modules/luci-base/po/zh_Hans/base.po"
if [ -f "$BASE_PO" ]; then
    grep -q 'msgid "Control"' "$BASE_PO" || printf '\nmsgid "Control"\nmsgstr "控制"\n' >> "$BASE_PO"
    grep -q 'msgid "NAS"' "$BASE_PO" || printf '\nmsgid "NAS"\nmsgstr "网络存储"\n' >> "$BASE_PO"
    grep -q 'msgid "VPN"' "$BASE_PO" || printf '\nmsgid "VPN"\nmsgstr "魔法网络"\n' >> "$BASE_PO"
fi

# 2. 精准拉取独立插件到 package/custom/（确保 make defconfig 100% 扫描到）
mkdir -p package/custom
rm -rf feeds/luci/themes/luci-theme-argon package/feeds/luci/luci-theme-argon
rm -rf feeds/luci/applications/luci-app-argon-config package/feeds/luci/luci-app-argon-config
rm -rf feeds/luci/applications/luci-app-adguardhome package/feeds/luci/luci-app-adguardhome

git clone --depth 1 -b master https://github.com/jerrykuku/luci-theme-argon.git package/custom/luci-theme-argon
git clone --depth 1 -b master https://github.com/jerrykuku/luci-app-argon-config.git package/custom/luci-app-argon-config
git clone --depth 1 -b master https://github.com/rufengsuixing/luci-app-adguardhome.git package/custom/luci-app-adguardhome
git clone --depth 1 -b main https://github.com/esirplayground/luci-app-poweroff.git package/custom/luci-app-poweroff

# 直接提取 iStore (luci-app-store + luci-lib-taskd + luci-lib-xterm + taskd) 与 luci-app-quickstart
git clone --depth 1 -b main https://github.com/linkease/istore.git /tmp/istore_src
cp -a /tmp/istore_src/luci/* package/custom/
rm -rf /tmp/istore_src

git clone --depth 1 -b master https://github.com/linkease/nas-packages.git /tmp/nas_pkg_src
cp -a /tmp/nas_pkg_src/network/services/quickstart package/custom/
rm -rf /tmp/nas_pkg_src

git clone --depth 1 -b main https://github.com/linkease/nas-packages-luci.git /tmp/nas_luci_src
cp -a /tmp/nas_luci_src/luci/luci-app-quickstart package/custom/
rm -rf /tmp/nas_luci_src

# 修复 package/custom/ 中含 -rN 后缀的 PKG_VERSION（防止 OpenWrt 25.12 dumpinfo/apk 校验失败）
while IFS= read -r f; do
    PKG_VER=$(grep "^PKG_VERSION:=" "$f" | head -1 | cut -d= -f2)
    VER_MAIN=$(echo "$PKG_VER" | sed 's/-r[0-9]*$//')
    VER_REL=$(echo "$PKG_VER" | sed -n 's/.*-r\([0-9]*\)$/\1/p')
    [ -z "$VER_REL" ] && continue
    echo "Fixing -rN version in $f: $PKG_VER -> $VER_MAIN (release $VER_REL)"
    sed -i "s|^PKG_VERSION:=${PKG_VER}$|PKG_VERSION:=${VER_MAIN}|" "$f"
    if grep -q "^PKG_RELEASE:=" "$f"; then
        sed -i "s|^PKG_RELEASE:=.*|PKG_RELEASE:=${VER_REL}|" "$f"
    else
        sed -i "/^PKG_VERSION:=${VER_MAIN}$/a PKG_RELEASE:=${VER_REL}" "$f"
    fi
done < <(grep -rl "^PKG_VERSION:=.*-r[0-9]" package/custom/ || true)

# 3. 配置主路由默认管理 IP 为 192.168.123.2，主机名为 X86Wrt（保留主路由 LAN DHCP/IPv6）
sed -i 's/192.168.1.1/192.168.123.2/g' package/base-files/files/bin/config_generate
sed -i "s/hostname='.*'/hostname='X86Wrt'/g" package/base-files/files/bin/config_generate

# 4. 写入 2.5G 主路由内核网络性能调优（激活 BBR、扩容连接追踪表、优化缓冲区）
mkdir -p files/etc/sysctl.d
cat > files/etc/sysctl.d/99-router-perf.conf <<'EOF'
net.core.default_qdisc=fq_codel
net.ipv4.tcp_congestion_control=bbr
net.ipv4.tcp_fastopen=3
net.netfilter.nf_conntrack_max=131072
net.core.rmem_max=16777216
net.core.wmem_max=16777216
net.core.netdev_max_backlog=16384
net.core.netdev_budget=600
EOF

# 5. 写入首次启动 uci-defaults（全中文、Argon 主题、时区、irqbalance、修复 AGH 路径与纯 nftables）
mkdir -p files/etc/uci-defaults
cat > files/etc/uci-defaults/99-custom-mainrouter <<'EOF'
#!/bin/sh

# 默认语言设为简体中文，默认主题设为 Argon
uci -q set luci.main.lang='zh_cn'
uci -q set luci.themes.Argon='/luci-static/argon'
uci -q set luci.main.mediaurlbase='/luci-static/argon'
uci -q commit luci

# 时区设为 Asia/Shanghai
uci -q set system.@system[0].zonename='Asia/Shanghai'
uci -q set system.@system[0].timezone='CST-8'
uci -q commit system

# 启用 irqbalance 均衡多核网卡中断（适配 Unraid 多核 vCPU + 直通 Intel I226-V）
if [ -f /etc/config/irqbalance ]; then
    uci -q set irqbalance.irqbalance.enabled='1'
    uci -q commit irqbalance
fi

# 自动对齐官方 adguardhome 二进制路径，并将 workdir 迁至 /etc/AdGuardHome 避免同名冲突；
# 同时保持 redirect='none'，避免在纯 firewall4 (nftables) 环境下调用旧版 iptables 重定向
if [ -f /etc/config/AdGuardHome ]; then
    mkdir -p /etc/AdGuardHome
    if [ -x /usr/bin/AdGuardHome ]; then
        uci -q set AdGuardHome.AdGuardHome.binpath='/usr/bin/AdGuardHome'
    elif [ -x /usr/bin/adguardhome ]; then
        uci -q set AdGuardHome.AdGuardHome.binpath='/usr/bin/adguardhome'
    fi
    uci -q set AdGuardHome.AdGuardHome.workdir='/etc/AdGuardHome'
    uci -q set AdGuardHome.AdGuardHome.redirect='none'
    uci -q commit AdGuardHome
fi

exit 0
EOF
chmod +x files/etc/uci-defaults/99-custom-mainrouter

# 6. 预置 OpenClash Meta (mihomo) 内核与 GeoIP/GeoSite 规则库
mkdir -p files/etc/openclash/core
MIHOMO_RELEASE=$(curl -fsSL https://api.github.com/repos/MetaCubeX/mihomo/releases/latest || true)
MIHOMO_URL=$(echo "$MIHOMO_RELEASE" | grep -oE 'https://[^"]+mihomo-linux-amd64-v3-v[0-9.]+\.gz' | head -1)
[ -z "$MIHOMO_URL" ] && MIHOMO_URL=$(echo "$MIHOMO_RELEASE" | grep -oE 'https://[^"]+mihomo-linux-amd64-compatible-v[0-9.]+\.gz' | head -1)
if [ -n "$MIHOMO_URL" ]; then
    echo "Pre-downloading OpenClash Meta core: $MIHOMO_URL"
    if curl -fsSL "$MIHOMO_URL" | gunzip > files/etc/openclash/core/clash_meta; then
        chmod +x files/etc/openclash/core/clash_meta
    else
        rm -f files/etc/openclash/core/clash_meta
    fi
fi

curl -fsSL -o files/etc/openclash/Country.mmdb \
    https://github.com/MetaCubeX/meta-rules-dat/releases/download/latest/country.mmdb || true
curl -fsSL -o files/etc/openclash/GeoIP.dat \
    https://github.com/MetaCubeX/meta-rules-dat/releases/download/latest/geoip.dat || true
curl -fsSL -o files/etc/openclash/GeoSite.dat \
    https://github.com/MetaCubeX/meta-rules-dat/releases/download/latest/geosite.dat || true

# 7. 预置 AdGuard Home 官方 amd64 静态二进制核心（跳过耗时的源码编译与 Go 1.27 工具链）
mkdir -p files/usr/bin
AGH_URL=$(curl -fsSL https://api.github.com/repos/AdguardTeam/AdGuardHome/releases/latest | grep -oE 'https://[^"]+AdGuardHome_linux_amd64\.tar\.gz' | head -1 || true)
if [ -n "$AGH_URL" ]; then
    echo "Pre-downloading AdGuard Home core: $AGH_URL"
    rm -rf /tmp/agh_core && mkdir -p /tmp/agh_core
    if curl -fsSL "$AGH_URL" | tar -xz -C /tmp/agh_core && [ -f /tmp/agh_core/AdGuardHome/AdGuardHome ]; then
        cp -f /tmp/agh_core/AdGuardHome/AdGuardHome files/usr/bin/AdGuardHome
        chmod +x files/usr/bin/AdGuardHome
    fi
    rm -rf /tmp/agh_core
fi

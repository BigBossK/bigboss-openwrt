#!/bin/bash
#=================================================
# ImmortalWrt (VIKINGYFY NSS) 红米 AX6 定制脚本
# 用法: ./imm2.sh [main|bypass]
#=================================================

MODE="${1:-main}"

# 1. 安全补充汉化（先判重，避免 msgfmt 报 duplicate message）
BASE_PO="feeds/luci/modules/luci-base/po/zh_Hans/base.po"
if [ -f "$BASE_PO" ]; then
    grep -q 'msgid "Control"' "$BASE_PO" || printf '\nmsgid "Control"\nmsgstr "控制"\n' >> "$BASE_PO"
    grep -q 'msgid "NAS"' "$BASE_PO" || printf '\nmsgid "NAS"\nmsgstr "网络存储"\n' >> "$BASE_PO"
    grep -q 'msgid "VPN"' "$BASE_PO" || printf '\nmsgid "VPN"\nmsgstr "魔法网络"\n' >> "$BASE_PO"
    grep -q 'msgid "Temperature"' "$BASE_PO" || printf '\nmsgid "Temperature"\nmsgstr "温度"\n' >> "$BASE_PO"
fi

# 2. 精准拉取独立插件到 package/custom/（确保 make defconfig 100% 识别）
mkdir -p package/custom
rm -rf feeds/luci/themes/luci-theme-argon package/feeds/luci/luci-theme-argon
rm -rf feeds/luci/applications/luci-app-argon-config package/feeds/luci/luci-app-argon-config

git clone --depth 1 -b master https://github.com/jerrykuku/luci-theme-argon.git package/custom/luci-theme-argon
git clone --depth 1 -b master https://github.com/jerrykuku/luci-app-argon-config.git package/custom/luci-app-argon-config
git clone --depth 1 -b main https://github.com/esirplayground/luci-app-poweroff.git package/custom/luci-app-poweroff

# 直接提取 iStore 与 luci-app-quickstart 到 package/custom/（保留原生空 PKG_RELEASE，兼容 opkg/apk）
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

# 3. 允许 Dropbear SSH 监听所有接口
sed -i '/option Interface/d' package/network/services/dropbear/files/dropbear.config

# 4. 修复 nlbwmon netlink 接收缓冲区与常规网络调优
mkdir -p files/etc/sysctl.d
cat > files/etc/sysctl.d/99-ax6-perf.conf <<'EOF'
net.core.rmem_max=1048576
net.core.wmem_max=1048576
net.netfilter.nf_conntrack_max=65536
EOF

# 5. 按主路由 / 旁路由(AP) 区分默认 IP、主机名与 uci-defaults
mkdir -p files/etc/uci-defaults

if [ "$MODE" = "bypass" ]; then
    sed -i 's/192.168.1.1/192.168.123.2/g' package/base-files/files/bin/config_generate
    sed -i "s/hostname='.*'/hostname='AX6-Bypass'/g" package/base-files/files/bin/config_generate

    cat > files/etc/uci-defaults/99-ax6-custom <<'EOF'
#!/bin/sh

# 默认语言设为简体中文，默认主题设为 Argon
uci -q set luci.main.lang='zh_cn'
uci -q set luci.themes.Argon='/luci-static/argon'
uci -q set luci.main.mediaurlbase='/luci-static/argon'
uci -q commit luci

uci -q set system.@system[0].zonename='Asia/Shanghai'
uci -q set system.@system[0].timezone='CST-8'
uci -q commit system

# 旁路由 / 无线 AP 模式：本机 192.168.123.2，网关与 DNS 指向主路由 192.168.123.1
uci -q set network.lan.ipaddr='192.168.123.2'
uci -q set network.lan.netmask='255.255.255.0'
uci -q set network.lan.gateway='192.168.123.1'
uci -q delete network.lan.dns
uci -q add_list network.lan.dns='192.168.123.1'
uci -q commit network

# 关闭 LAN DHCPv4 / DHCPv6 / RA，避免与主路由冲突
uci -q set dhcp.lan.ignore='1'
uci -q set dhcp.lan.ra='disabled'
uci -q set dhcp.lan.dhcpv6='disabled'
uci -q commit dhcp

# 默认无线国家码设为 CN
for radio in radio0 radio1; do
    if uci -q get "wireless.${radio}" >/dev/null 2>&1; then
        uci -q set "wireless.${radio}.country=CN"
    fi
done
uci -q commit wireless

# 启用 irqbalance
if [ -f /etc/config/irqbalance ]; then
    uci -q set irqbalance.irqbalance.enabled='1'
    uci -q commit irqbalance
fi

exit 0
EOF
else
    sed -i 's/192.168.1.1/192.168.123.1/g' package/base-files/files/bin/config_generate
    sed -i "s/hostname='.*'/hostname='AX6-Main'/g" package/base-files/files/bin/config_generate

    cat > files/etc/uci-defaults/99-ax6-custom <<'EOF'
#!/bin/sh

# 默认语言设为简体中文，默认主题设为 Argon
uci -q set luci.main.lang='zh_cn'
uci -q set luci.themes.Argon='/luci-static/argon'
uci -q set luci.main.mediaurlbase='/luci-static/argon'
uci -q commit luci

uci -q set system.@system[0].zonename='Asia/Shanghai'
uci -q set system.@system[0].timezone='CST-8'
uci -q commit system

# 默认无线国家码设为 CN
for radio in radio0 radio1; do
    if uci -q get "wireless.${radio}" >/dev/null 2>&1; then
        uci -q set "wireless.${radio}.country=CN"
    fi
done
uci -q commit wireless

# 启用 irqbalance
if [ -f /etc/config/irqbalance ]; then
    uci -q set irqbalance.irqbalance.enabled='1'
    uci -q commit irqbalance
fi

exit 0
EOF
fi

chmod +x files/etc/uci-defaults/99-ax6-custom

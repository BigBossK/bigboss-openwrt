#!/bin/bash
#=================================================
# ImmortalWrt (VIKINGYFY NSS) 红米 AX6 feeds 配置脚本
#=================================================

# 官方源替换为 GitHub 镜像加速
sed -i 's|git.openwrt.org/feed|github.com/openwrt|g' feeds.conf.default
sed -i 's|git.openwrt.org/project|github.com/openwrt|g' feeds.conf.default

# 精准引入外部插件源（iStore 与 QuickStart 由 imm2.sh 直接提取到 package/custom/）
echo 'src-git lucky https://github.com/gdy666/luci-app-lucky;main' >> feeds.conf.default

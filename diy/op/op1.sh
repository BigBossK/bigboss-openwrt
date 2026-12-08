#!/bin/bash
#=================================================
# OpenWrt 25.12 X86 Unraid 主路由 feeds 配置脚本
#=================================================

# 将官方源替换为 GitHub 镜像，加速拉取
sed -i 's|git.openwrt.org/feed|github.com/openwrt|g' feeds.conf.default
sed -i 's|git.openwrt.org/project|github.com/openwrt|g' feeds.conf.default

# 精准引入外部插件源（替代整仓 kenzok8，杜绝依赖污染与版本冲突）
echo 'src-git openclash https://github.com/vernesong/OpenClash' >> feeds.conf.default
echo 'src-git istore https://github.com/linkease/istore;main' >> feeds.conf.default
echo 'src-git nas https://github.com/linkease/nas-packages;master' >> feeds.conf.default
echo 'src-git nas_luci https://github.com/linkease/nas-packages-luci;main' >> feeds.conf.default
echo 'src-git lucky https://github.com/gdy666/luci-app-lucky;main' >> feeds.conf.default

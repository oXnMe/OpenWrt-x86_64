#!/bin/bash
#
# Copyright (c) 2019-2020 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part2.sh
# Description: OpenWrt DIY script part 2 (After Update feeds)
#

# 清理冲突与问题包
rm -rf feeds/luci/themes/luci-theme-argon
rm -rf feeds/luci/themes/luci-theme-argon-mod
rm -rf feeds/luci/applications/luci-app-serverchan
# 移除仅限 aarch64 的 fttr-zte-mesh，绕过上游 Kconfig 循环依赖
rm -rf feeds/packages/pon/fttr-zte-mesh package/feeds/packages/fttr-zte-mesh tmp/.packageinfo tmp/.config-package.in

# ssrp
if [ "$ENABLE_SSRP" = "true" ]; then
    echo "CONFIG_PACKAGE_luci-app-ssr-plus=y" >> .config
    echo "CONFIG_PACKAGE_luci-i18n-ssr-plus-zh-cn=y" >> .config
fi

# passwall2
if [ "$ENABLE_PASSWALL2" = "true" ]; then
    echo "CONFIG_PACKAGE_luci-app-passwall2=y" >> .config
    echo "CONFIG_PACKAGE_luci-i18n-passwall2-zh-cn=y" >> .config
    echo "CONFIG_PACKAGE_luci-app-passwall2_Basic_Core_All=y" >> .config
    echo "# CONFIG_PACKAGE_luci-app-passwall2_Iptables_Transparent_Proxy is not set" >> .config
    echo "CONFIG_PACKAGE_luci-app-passwall2_Nftables_Transparent_Proxy=y" >> .config
    echo "CONFIG_PACKAGE_luci-app-passwall2_INCLUDE_Haproxy=y" >> .config
    echo "CONFIG_PACKAGE_luci-app-passwall2_INCLUDE_Hysteria=y" >> .config
    echo "CONFIG_PACKAGE_hysteria=y" >> .config
fi

# iStore
if [ "$ENABLE_ISTORE" = "true" ]; then
    echo "CONFIG_PACKAGE_luci-app-store=y" >> .config
    echo "CONFIG_PACKAGE_luci-i18n-store-zh-cn=y" >> .config
fi

# uugamebooster
if [ "$ENABLE_UUGAMEBOOSTER" = "true" ]; then
    pushd $GITHUB_WORKSPACE/uugamebooster
    bash update_makefile.sh || echo "[uugamebooster] API unreachable, using hardcoded version in Makefile"
    popd
    rm -rf feeds/packages/net/uugamebooster
    cp -r $GITHUB_WORKSPACE/uugamebooster feeds/packages/net/uugamebooster
    echo "CONFIG_PACKAGE_luci-app-uugamebooster=y" >> .config
    echo "CONFIG_PACKAGE_luci-i18n-uugamebooster-zh-cn=y" >> .config
    echo "CONFIG_PACKAGE_uugamebooster=y" >> .config
fi

# bxplug
if [ "$ENABLE_BXPLUG" = "true" ]; then
    echo "CONFIG_PACKAGE_bxplug=y" >> .config
fi

# komari-agent
if [ "$ENABLE_KOMARI_AGENT" = "true" ]; then
    echo "CONFIG_PACKAGE_komari-agent=y" >> .config
    echo "CONFIG_PACKAGE_luci-app-komari-agent=y" >> .config
    echo "CONFIG_PACKAGE_luci-i18n-komari-agent-zh-cn=y" >> .config
fi

# 默认主题设为 maofan（99-default-settings 排在 30_* 主题脚本之后，仅首启生效一次）
sed -i "\$i uci set luci.main.mediaurlbase='/luci-static/maofan'" package/lean/default-settings/files/zzz-default-settings
sed -i "\$i uci commit luci" package/lean/default-settings/files/zzz-default-settings

# 首启启用并拉起 maofan 采集守护进程（固件构建不执行包 postinst）
sed -i "\$i /etc/init.d/maofan-collector enable" package/lean/default-settings/files/zzz-default-settings
sed -i "\$i /etc/init.d/maofan-collector start" package/lean/default-settings/files/zzz-default-settings

# 自定义源（LEDE 已切至 apk，kiddin9 源暂不支持 packages.adb，先注释）
# echo 'https://dl.openwrt.ai/latest/packages/x86_64/kiddin9/packages.adb' >> package/system/apk/files/customfeeds.list

# 修改默认网络设置（IP、LAN/WAN 网口及 WAN PPPoE）
sed -i 's/192.168.1.1/192.168.123.1/g' package/base-files/files/bin/config_generate
# 在读取 board.json 之后覆盖网口；wan 不设 ports 避免被桥接为 br-wan
sed -i '/\[ -n "\$device" -o -n "\$ports" \] || return/i\
\t[ "$1" = "lan" ] && { ports="eth1 eth2 eth3"; device=""; }\n\t[ "$1" = "wan" ] && { device="eth0"; ports=""; }' package/base-files/files/bin/config_generate
sed -i "\$i uci set network.wan.proto='pppoe'" package/lean/default-settings/files/zzz-default-settings
sed -i "\$i uci set network.wan.username='test'" package/lean/default-settings/files/zzz-default-settings
sed -i "\$i uci set network.wan.password='123456'" package/lean/default-settings/files/zzz-default-settings
sed -i "\$i uci commit network" package/lean/default-settings/files/zzz-default-settings

# x86 型号仅显示 CPU 型号
sed -i 's/^echo -n "\$arch.*/echo -n "$arch"/' package/lean/autocore/files/x86/sbin/cpuinfo

# 修改本地时间格式
sed -i 's/os.date()/os.date("%a %Y-%m-%d %H:%M:%S")/g' package/lean/autocore/files/*/index.htm

# 修改版本为编译日期
date_version=$(date +"%y.%m.%d")
orig_version=$(cat "package/lean/default-settings/files/zzz-default-settings" | grep DISTRIB_REVISION= | awk -F "'" '{print $2}')
sed -i "s/${orig_version}/R${date_version} by Ellison/g" package/lean/default-settings/files/zzz-default-settings

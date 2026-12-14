#!/bin/bash
#
# Copyright (c) 2019-2020 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part1.sh
# Description: OpenWrt DIY script part 1 (Before Update feeds)
#

# ssrp
if [ "$ENABLE_SSRP" = "true" ]; then
    git clone -b master --depth=1 https://github.com/fw876/helloworld.git package/luci-app-ssr-plus \
        || { echo "::error::clone helloworld 失败"; exit 1; }
fi

# passwall2
if [ "$ENABLE_PASSWALL2" = "true" ]; then
    git clone --depth=1 https://github.com/Openwrt-Passwall/openwrt-passwall2 package/luci-app-passwall2 \
        || { echo "::error::clone openwrt-passwall2 失败"; exit 1; }
    # 仅稀疏检出 hysteria，避免覆盖 feeds/packages 同名包
    git clone --depth=1 --filter=blob:none --sparse https://github.com/Openwrt-Passwall/openwrt-passwall-packages /tmp/passwall-packages-src \
        || { echo "::error::clone openwrt-passwall-packages 失败"; exit 1; }
    git -C /tmp/passwall-packages-src sparse-checkout set hysteria \
        || { echo "::error::sparse-checkout hysteria 失败"; exit 1; }
    cp -r /tmp/passwall-packages-src/hysteria package/hysteria
    rm -rf /tmp/passwall-packages-src
fi

# argon
git clone --depth=1 https://github.com/jerrykuku/luci-theme-argon.git package/luci-theme-argon \
    || { echo "::error::clone luci-theme-argon 失败"; exit 1; }
git clone --depth=1 https://github.com/jerrykuku/luci-app-argon-config.git package/luci-app-argon-config \
    || { echo "::error::clone luci-app-argon-config 失败"; exit 1; }
# 新版 argon 从 background/ 目录加载本地登录背景
mkdir -p package/luci-theme-argon/htdocs/luci-static/argon/background
cp -f "$GITHUB_WORKSPACE/images/bg1.jpg" package/luci-theme-argon/htdocs/luci-static/argon/background/bg1.jpg

# maofan
git clone --depth=1 https://github.com/huladabang/luci-theme-maofan /tmp/luci-theme-maofan-src \
    || { echo "::error::clone luci-theme-maofan 失败"; exit 1; }
rm -rf /tmp/luci-theme-maofan-src/.git /tmp/luci-theme-maofan-src/.github \
       /tmp/luci-theme-maofan-src/docs /tmp/luci-theme-maofan-src/tests \
       /tmp/luci-theme-maofan-src/scripts
cp -r /tmp/luci-theme-maofan-src/packages/. package/
rm -rf /tmp/luci-theme-maofan-src
ls -d package/luci-theme-maofan package/luci-app-maofan package/maofan-data package/maofan-stun

# serverchan
git clone --depth=1 https://github.com/tty228/luci-app-wechatpush.git package/luci-app-wechatpush \
    || { echo "::error::clone luci-app-wechatpush 失败"; exit 1; }

# openappfilter
git clone --depth=1 https://github.com/destan19/OpenAppFilter.git package/OpenAppFilter \
    || { echo "::error::clone OpenAppFilter 失败"; exit 1; }

# lucky
git clone --depth=1 https://github.com/gdy666/luci-app-lucky.git package/lucky \
    || { echo "::error::clone luci-app-lucky 失败"; exit 1; }

# iStore
if [ "$ENABLE_ISTORE" = "true" ]; then
    git clone --depth=1 https://github.com/linkease/istore /tmp/istore-src \
        || { echo "::error::clone istore 失败"; exit 1; }
    mv /tmp/istore-src/luci/* package/
    rm -rf /tmp/istore-src
fi

# 在线用户
git clone --depth=1 --filter=blob:none --sparse https://github.com/haiibo/packages /tmp/haiibo-packages-src \
    || { echo "::error::clone haiibo/packages 失败"; exit 1; }
git -C /tmp/haiibo-packages-src sparse-checkout set luci-app-onliner \
    || { echo "::error::sparse-checkout luci-app-onliner 失败"; exit 1; }
mv /tmp/haiibo-packages-src/luci-app-onliner package/
rm -rf /tmp/haiibo-packages-src
sed -i '$i uci set nlbwmon.@nlbwmon[0].refresh_interval=2s' package/lean/default-settings/files/zzz-default-settings
sed -i '$i uci commit nlbwmon' package/lean/default-settings/files/zzz-default-settings
chmod 755 package/luci-app-onliner/root/usr/share/onliner/setnlbw.sh

# bxplug
if [ "$ENABLE_BXPLUG" = "true" ]; then
    BXPLUG_CURL_ARGS=(-fsSL)
    if [ -n "$GITHUB_TOKEN" ]; then
        BXPLUG_CURL_ARGS+=(-H "Authorization: Bearer $GITHUB_TOKEN" -H "X-GitHub-Api-Version: 2022-11-28")
    fi
    BXPLUG_INFO=$(curl "${BXPLUG_CURL_ARGS[@]}" "https://api.github.com/repos/linkease/istore-repo/contents/bin/packages/x86_64/nas" | grep -o 'bxplug_[^"]*\.ipk' | head -n 1)

    if [ -z "$BXPLUG_INFO" ]; then
        echo "::error::获取 bxplug ipk 列表失败（可能命中 GitHub API 限流或上游路径变更）"
        exit 1
    fi

    mkdir -p package/bxplug
    curl -fsSL -o "package/bxplug/$BXPLUG_INFO" "https://github.com/linkease/istore-repo/raw/refs/heads/main/bin/packages/x86_64/nas/$BXPLUG_INFO" \
        || { echo "::error::下载 $BXPLUG_INFO 失败"; exit 1; }

    cat << 'STRIP_EOF' > package/bxplug/strip_ads.py
import os
import sys


def strip_ready_block(html):
    marker = "$(document).ready("
    start = html.find(marker)
    if start < 0:
        return html
    brace_open = html.find("{", start)
    if brace_open < 0:
        return html
    depth = 0
    i = brace_open
    while i < len(html):
        ch = html[i]
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                j = i + 1
                while j < len(html) and html[j] in " \t":
                    j += 1
                if j < len(html) and html[j] == ")":
                    j += 1
                while j < len(html) and html[j] in " \t":
                    j += 1
                if j < len(html) and html[j] == ";":
                    j += 1
                line_start = html.rfind("\n", 0, start) + 1
                return html[:line_start] + html[j:]
        i += 1
    return html


def strip_index_html(path):
    if not os.path.exists(path):
        return False
    with open(path, encoding="utf-8") as f:
        html = f.read()

    original = html

    marker = '<div class="cbi-map-descr">'
    start = html.find(marker)
    if start >= 0:
        depth = 0
        i = start
        tag_end = html.find(">", start)
        pos = tag_end + 1
        closed = -1
        while pos < len(html):
            nxt_open = html.find("<div", pos)
            nxt_close = html.find("</div>", pos)
            if nxt_close < 0:
                break
            if nxt_open >= 0 and nxt_open < nxt_close:
                depth += 1
                pos = nxt_open + 4
            else:
                if depth == 0:
                    closed = nxt_close + len("</div>")
                    break
                depth -= 1
                pos = nxt_close + 6
        if closed > 0:
            html = html[:start] + html[closed:]

    html = strip_ready_block(html)

    html = html.replace("https://cloud.beeconx.com.cn/api/ocean/materialPlatform/materialFile/getCurrentPluginAdBannerImage", "")
    html = html.replace("<%:【淘宝店】%>", "")
    html = html.replace("<%:【官网】%>", "")

    if html != original:
        with open(path, "w", encoding="utf-8") as f:
            f.write(html)
        return True
    return False


def strip_bm_js(js_dir):
    if not os.path.isdir(js_dir):
        return False
    target = None
    for fn in sorted(os.listdir(js_dir)):
        if fn.startswith("index-") and fn.endswith(".js"):
            p = os.path.join(js_dir, fn)
            with open(p, encoding="utf-8") as f:
                if "additionBannerInfo" in f.read():
                    target = p
                    break
    if not target:
        return False

    with open(target, encoding="utf-8") as f:
        s = f.read()
    original = s

    s = s.replace(
        'S=async()=>{let p=await at(new Date);O.value=p.data}',
        'S=async()=>{}',
    )

    s = s.replace('Ue("【淘宝店】")', '""')
    s = s.replace('Ue("【官网】")', '""')

    start_marker = 'R("div",null,[c(o,{type:"primary",style:{"margin-right":"2rem"},href:a(O).additionBannerInfo.taobao'
    start = s.find(start_marker)
    if start >= 0:
        end_marker = ',R("div",null,[c(P,'
        end = s.find(end_marker, start)
        if end >= 0:
            s = s[:start] + s[end + 1:]

    if s != original:
        with open(target, "w", encoding="utf-8") as f:
            f.write(s)
        return True
    return False


def main():
    data_root = sys.argv[1] if len(sys.argv) > 1 else "."
    changed = []

    idx = os.path.join(data_root, "usr/lib/lua/luci/view/beeconmini/index.htm")
    if strip_index_html(idx):
        changed.append("index.htm")

    js_dir = os.path.join(data_root, "www/luci-static/resources/beeconmini")
    if strip_bm_js(js_dir):
        changed.append("bm JS (index-*.js)")

    if changed:
        print("strip_ads: 已清除广告 -> " + ", ".join(changed))
    else:
        print("strip_ads: 未发现广告内容 (无需修改)")


if __name__ == "__main__":
    main()
STRIP_EOF

    cat << 'FIX_EOF' > package/bxplug/fix_libuci.sh
#!/bin/sh
set -e
STAGING_DIR="$1"
STAGING_DIR_HOST="$2"
PKG_DIR="$3"

UCI=""
for d in "$STAGING_DIR/usr/lib" "$STAGING_DIR/lib" "$STAGING_DIR_HOST/usr/lib"; do
    for f in "$d"/libuci.so.[0-9]*; do
        if [ -f "$f" ]; then
            UCI="$f"
            break 2
        fi
    done
done

if [ -z "$UCI" ]; then
    echo "fix_libuci: WARN versioned libuci.so.* not found under staging"
    echo "fix_libuci: build fix relies on extra_provides; runtime libuci.so NOT shipped"
    exit 0
fi

SON=$(basename "$UCI")
mkdir -p "$PKG_DIR/usr/lib"
ln -sf "/lib/$SON" "$PKG_DIR/usr/lib/libuci.so"
echo "fix_libuci: ship usr/lib/libuci.so -> /lib/$SON"
echo "fix_libuci: done"
FIX_EOF

    cat << 'EOF' > package/bxplug/Makefile
include $(TOPDIR)/rules.mk

PKG_NAME:=bxplug
PKG_VERSION:=$(shell ls $(CURDIR) | grep -oE '[0-9]+\.[0-9]+\.[0-9]+(-[0-9]+)?' | head -n 1)
PKG_RELEASE:=1

include $(INCLUDE_DIR)/package.mk

define Package/bxplug
  SECTION:=net
  CATEGORY:=Network
  TITLE:=iStore bxplug (Binary, ads stripped)
  DEPENDS:=+libuci
endef

define Package/bxplug/description
  Precompiled bxplug package from istore-repo, with promotional ads removed at build time.
endef

define Package/bxplug/extra_provides
echo "libuci.so"
endef

define Build/Compile
endef

define Package/bxplug/install
	mkdir -p $(PKG_BUILD_DIR)/ipk_tmp
	tar -C $(PKG_BUILD_DIR)/ipk_tmp -xzf $(CURDIR)/bxplug_$(PKG_VERSION)_x86_64.ipk
	tar -C $(1) -xzf $(PKG_BUILD_DIR)/ipk_tmp/data.tar.gz
	python3 $(CURDIR)/strip_ads.py $(1)
	sh $(CURDIR)/fix_libuci.sh $(STAGING_DIR) $(STAGING_DIR_HOST) $(1)
	rm -rf $(PKG_BUILD_DIR)/ipk_tmp
endef

$(eval $(call BuildPackage,bxplug))
EOF
fi

# komari-agent
if [ "$ENABLE_KOMARI_AGENT" = "true" ]; then
    git clone --depth=1 https://github.com/oXnMe/openwrt-komari-agent.git package/openwrt-komari-agent \
        || { echo "::error::clone openwrt-komari-agent 失败"; exit 1; }
fi
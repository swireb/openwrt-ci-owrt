#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

#移除luci-app-attendedsysupgrade
find ./feeds/luci/collections/ -type f -name "Makefile" -exec sed -i "/attendedsysupgrade/d" {} +
#修改默认主题
find ./feeds/luci/collections/ -type f -name "Makefile" -exec sed -i "s/luci-theme-bootstrap/luci-theme-$WRT_THEME/g" {} +
#修改immortalwrt.lan关联IP
find ./feeds/luci/modules/luci-mod-system/ -type f -name "flash.js" -exec sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" {} +
#添加编译日期标识
find ./feeds/luci/modules/luci-mod-status/ -type f -name "10_system.js" -exec sed -i "s/(\(luciversion || ''\))/(\1) + (' \/ $WRT_MARK-$WRT_DATE')/g" {} +

#修改默认WIFI账号密码
WIFI_UC="./package/network/config/wifi-scripts/files/lib/wifi/mac80211.uc"
ROUTER_TOOL="./package/emortal/luci-app-router-tool/root/etc/config/router-tool"
if [ -n "$WRT_SSID" ] && [ -n "$WRT_WORD" ]; then
	# 写入独立预设文件，确保禁用 luci-app-router-tool 时 mac80211.uc 仍可读取默认 WiFi 配置
	mkdir -p ./files/etc/config
	cat > ./files/etc/config/router-tool <<EOF
config wireless 'defaults'
	option ssid '$WRT_SSID'
	option key '$WRT_WORD'
EOF
	[ -f "$ROUTER_TOOL" ] && sed -i "s/ssid '.*'/ssid '$WRT_SSID'/g; s/key '.*'/key '$WRT_WORD'/g" "$ROUTER_TOOL"
	if [ -f "$WIFI_UC" ]; then
		sed -i \
			-e "s/ssid '.*'/ssid '$WRT_SSID'/g" \
			-e "s/key '.*'/key '$WRT_WORD'/g" \
			-e "s/'OWRT'/'$WRT_SSID'/g" \
			-e "s/'12345678'/'$WRT_WORD'/g" \
			-e "s/return substr(hostname, 0, size) + '-' + suffix;/return preset ? preset.ssid : substr(hostname, 0, size) + '-' + suffix;/" \
			"$WIFI_UC"
	fi
fi

CFG_FILE="./package/base-files/files/bin/config_generate"
#修改默认IP地址
sed -i "s/192\.168\.[0-9]*\.[0-9]*/$WRT_IP/g" $CFG_FILE
#修改默认主机名
sed -i "s/hostname='.*'/hostname='$WRT_NAME'/g" $CFG_FILE

#配置文件修改
echo "CONFIG_PACKAGE_luci=y" >> ./.config
echo "CONFIG_LUCI_LANG_zh_Hans=y" >> ./.config
echo "CONFIG_PACKAGE_luci-theme-$WRT_THEME=y" >> ./.config
echo "CONFIG_PACKAGE_luci-app-$WRT_THEME=y" >> ./.config
echo "CONFIG_PACKAGE_luci-app-$WRT_THEME-config=y" >> ./.config

#引入私有扩展配置
if [ -f "$GITHUB_WORKSPACE/Config/PRIVATE.txt" ]; then
	echo "Applying private configurations from PRIVATE.txt..."
	cat $GITHUB_WORKSPACE/Config/PRIVATE.txt >> ./.config
fi

#手动调整的插件
if [ -n "$WRT_PACKAGE" ]; then
	echo -e "$WRT_PACKAGE" >> ./.config
fi

#高通平台调整
DTS_PATH="./target/linux/qualcommax/dts/"
if [[ "${WRT_TARGET^^}" == *"QUALCOMMAX"* ]]; then
	#无WIFI配置调整Q6大小
	if [[ "$WRT_WIFI" == "WIFI-NO" ]]; then
		find $DTS_PATH -type f ! -iname '*nowifi*' -exec sed -i 's/ipq6018.dtsi/ipq6018-nowifi.dtsi/g' {} +
		echo "qualcommax set up nowifi successfully!"
	fi
fi

#预置 OpenClash Meta (Mihomo) arm64 内核，绕过上游 Makefile $$CORE_ARCH 展开 Bug
if [[ "$WRT_TEST" != "true" ]] && grep -q '^CONFIG_PACKAGE_luci-app-openclash=y$' ./.config; then
	OC_CORE_DIR="./files/etc/openclash/core"
	OC_TMP=$(mktemp -d)
	mkdir -p "$OC_CORE_DIR"
	curl -fsSL --retry 3 --connect-timeout 30 -o "$OC_TMP/clash_meta.tar.gz" \
		"https://raw.githubusercontent.com/vernesong/OpenClash/core/master/meta/clash-linux-arm64.tar.gz"
	tar -xzf "$OC_TMP/clash_meta.tar.gz" -C "$OC_TMP" clash
	install -m 0755 "$OC_TMP/clash" "$OC_CORE_DIR/clash_meta"
	rm -rf "$OC_TMP"
	echo "openclash clash_meta core pre-bundled successfully!"
fi

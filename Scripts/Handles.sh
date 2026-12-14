#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

FEEDS_PATH="./feeds"
PACKAGE_PATH="./package"

#修补命令统一入口：FIX <名称> <守卫目录> <命令...>
#守卫目录不存在时直接跳过，保证在 bash -e 下不中断
FIX() {
	local NAME=$1
	local GUARD=$2
	shift 2

	[ -d "$GUARD" ] || [ -f "$GUARD" ] || return 0

	echo " "
	if "$@"; then
		echo "$NAME has been fixed!"
	else
		echo "$NAME fix failed; continuing!"
	fi
}

#关闭GnuTLS的TPM2自动探测，避免引入未声明的TSS2依赖
GNUTLS_FILE="$FEEDS_PATH/packages/libs/gnutls/Makefile"
FIX "gnutls" "$GNUTLS_FILE" sed -i '/package.mk/a CONFIGURE_ARGS += --without-tpm2' "$GNUTLS_FILE"

#修改argon主题字体和颜色
ARGON_FILE="$PACKAGE_PATH/luci-theme-argon/luci-app-argon-config/root/etc/config/argon"
FIX "theme-argon" "$ARGON_FILE" sed -i "s/primary '.*'/primary '#31a1a1'/g; s/'0.2'/'0.5'/g; s/'none'/'bing'/g; s/'600'/'normal'/g" "$ARGON_FILE"

#修改aurora菜单式样
AURORA_PATH="$PACKAGE_PATH/luci-app-aurora-config/root/usr/share/aurora"
FIX "theme-aurora" "$AURORA_PATH" find "$AURORA_PATH" -type f -name '*.template' -exec sed -i \
	"s/nav_type '.*'/nav_type 'dropdown'/g; s/struct_radius_base '.*'/struct_radius_base '0.125rem'/g" {} +

#精简OpenClash界面：移除自定义覆写脚本入口、顶部公告栏、右下角悬浮按钮及底部贡献者栏
OC_PATH="$PACKAGE_PATH/luci-app-openclash"
OC_OVERWRITE_SH="$OC_PATH/root/etc/openclash/custom/openclash_custom_overwrite.sh"
OC_CONFIG_JS="$OC_PATH/root/www/luci-static/resources/openclash/js/config_edit.js"
OC_CLIENT_LUA="$OC_PATH/luasrc/model/cbi/openclash/client.lua"
OC_STATUS_HTM="$OC_PATH/luasrc/view/openclash/status.htm"

FIX "openclash-overwrite-sh" "$OC_OVERWRITE_SH" rm -f "$OC_OVERWRITE_SH"
FIX "openclash-config-js" "$OC_CONFIG_JS" sed -i \
	-e "s|this.currentConfigFile = '/etc/openclash/custom/openclash_custom_overwrite.sh';|this.currentConfigFile = '/etc/openclash/overwrite/default';|g" \
	-e "/files.unshift({/,/});/{/openclash_custom_overwrite.sh/d; /files.unshift({/d; /path:.*openclash_custom_overwrite/d; /name:.*openclash_custom_overwrite/d; /^            });$/d;}" \
	"$OC_CONFIG_JS"
FIX "openclash-client-lua" "$OC_CLIENT_LUA" sed -i \
	-e "/openclash\/developer/d" \
	-e "/openclash\/guide/d" \
	"$OC_CLIENT_LUA"
FIX "openclash-status-htm" "$OC_STATUS_HTM" sed -i \
	-e '/<div class="announcement-card">/,/^                    <\/div>$/d' \
	-e '/<!-- Floating buttons: quick start guide + usage help -->/,/^            <\/div>$/d' \
	"$OC_STATUS_HTM"

#!/bin/sh
# netwatch_toggle.sh - SSH 手动开启 / 关闭
# 用法: sh /koolshare/scripts/netwatch_toggle.sh on
#       sh /koolshare/scripts/netwatch_toggle.sh off
# Web 界面上的"手动开启/关闭"按钮不走这个脚本, 它们直接调 netwatch_config.sh;
# 这个脚本只给 SSH 用, $1 就是 on/off, 不会和 Web API 的 id 混淆。
export KSROOT=/koolshare
. $KSROOT/scripts/base.sh

MODE="$1"
case "$MODE" in
  on|enable|1)
    NEW="1"
    WORD="开启"
    ;;
  off|disable|0)
    NEW="0"
    WORD="关闭"
    ;;
  *)
    echo "用法: sh /koolshare/scripts/netwatch_toggle.sh on|off"
    exit 1
    ;;
esac

dbus set netwatch_enable="$NEW"
# 用 start 分支应用配置: 只做 apply_cru, 不调 http_response
sh $KSROOT/scripts/netwatch_config.sh start
echo "netwatch 已手动${WORD}"
logger -t netwatch "手动${WORD}"

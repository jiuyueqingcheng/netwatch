#!/bin/sh
# netwatch_status.sh - 供 Web 界面轮询, 返回 JSON
export KSROOT=/koolshare
. $KSROOT/scripts/base.sh
eval $(dbus export netwatch)

STATE_FILE=$KSROOT/netwatch/state
LOG_FILE=$KSROOT/netwatch/netwatch.log
FAIL_COUNT=0
LAST_CHECK=""
LAST_STATUS="unknown"
LAST_REBOOT=""
REBOOT_TODAY=0
if [ -f "$STATE_FILE" ]; then
	while IFS='=' read -r k v; do
		case "$k" in
			fail_count) FAIL_COUNT="$v" ;;
			last_check) LAST_CHECK="$v" ;;
			last_status) LAST_STATUS="$v" ;;
			last_reboot) LAST_REBOOT="$v" ;;
			reboot_today) REBOOT_TODAY="$v" ;;
		esac
	done < "$STATE_FILE"
fi

CRU=$(cru l 2>/dev/null | grep -c netwatch)
UPTIME=$(cut -d. -f1 /proc/uptime 2>/dev/null)
WAN_IP=$(nvram get wan0_ipaddr 2>/dev/null)
[ -z "$WAN_IP" ] && WAN_IP=$(nvram get wan_ipaddr 2>/dev/null)

# 最近 5 行日志, 换行转成字面量 \n (反斜杠+n 两个字符), 供界面显示
# 注意: 不能用 awk printf "%s\\n", printf 会把 \n 再转回真正的换行,
# 真换行进到 JSON 字符串里就是非法 JSON, 界面 JSON.parse 一抛错,
# 轮询就停了, 状态永远卡在"获取中..."。这里用 sed 先转义再拼行。
LOG_TAIL=""
if [ -f "$LOG_FILE" ]; then
	LOG_TAIL=$(tail -n 5 "$LOG_FILE" 2>/dev/null | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | sed ':a;N;$!ba;s/\n/\\n/g')
fi

RESP="{\"enable\":\"${netwatch_enable}\",\"status\":\"${LAST_STATUS}\",\"fail_count\":\"${FAIL_COUNT}\",\"fail_times\":\"${netwatch_fail_times}\",\"last_check\":\"${LAST_CHECK}\",\"last_reboot\":\"${netwatch_last_reboot}\",\"reboot_today\":\"${REBOOT_TODAY}\",\"cru\":\"${CRU}\",\"uptime\":\"${UPTIME}\",\"wan_ip\":\"${WAN_IP}\",\"log\":\"${LOG_TAIL}\"}"
http_response "${RESP}"

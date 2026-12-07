#!/bin/sh
# netwatch_test.sh - Web 界面"立即检测"按钮调用, 立即 ping 一轮并返回 JSON
# 不改失败计数, 不触发重启, 只做一次实测
export KSROOT=/koolshare
. $KSROOT/scripts/base.sh
eval $(dbus export netwatch)

[ -z "$netwatch_targets" ] && netwatch_targets="223.5.5.5 114.114.114.114 8.8.8.8"
RESULTS=""
ONLINE=0
PING_MS=""
PING_TARGET=""
for target in $(echo "$netwatch_targets" | tr ',' ' '); do
	OUT=$(ping -c 2 -W 2 "$target" 2>/dev/null)
	if [ $? -eq 0 ]; then
		RESULTS="${RESULTS}${target}:OK "
		ONLINE=1
		if [ -z "$PING_TARGET" ]; then
			PING_TARGET="$target"
			PING_MS=$(echo "$OUT" | grep -o "time=[0-9.]*" | head -n 1 | cut -d= -f2)
		fi
	else
		RESULTS="${RESULTS}${target}:FAIL "
	fi
done
STATUS="offline"
[ "$ONLINE" = "1" ] && STATUS="online"

# 立即检测也把结果写进 dbus, 这样插件页不用等下一轮定时检测就能显示状态
if [ -x /usr/bin/dbus ]; then
	dbus set netwatch_last_status="$STATUS" >/dev/null 2>&1
	dbus set netwatch_last_check="$(date '+%Y-%m-%d %H:%M:%S')" >/dev/null 2>&1
	_WAN=$(nvram get wan0_ipaddr 2>/dev/null)
	[ -z "$_WAN" ] && _WAN=$(nvram get wan_ipaddr 2>/dev/null)
	[ -n "$_WAN" ] && dbus set netwatch_wan_ip="$_WAN" >/dev/null 2>&1
	# 同步最近五次 ping 历史(与定时检测共用同一个文件, 最新在前)
	HIST_FILE="$KSROOT/netwatch/ping_history"
	_NOWSTR=$(date '+%Y-%m-%d %H:%M:%S')
	if [ "$STATUS" = "online" ] && [ -n "$PING_MS" ]; then
		_REC="$_NOWSTR $PING_TARGET ${PING_MS}ms"
	elif [ "$STATUS" = "online" ]; then
		_REC="$_NOWSTR $PING_TARGET 已连通"
	else
		_REC="$_NOWSTR 全部超时"
	fi
	{ echo "$_REC"; cat "$HIST_FILE" 2>/dev/null; } | head -n 5 > "$HIST_FILE.tmp" 2>/dev/null && mv "$HIST_FILE.tmp" "$HIST_FILE" 2>/dev/null
	if [ -f "$HIST_FILE" ]; then
		_HIST=$(tr '\n' '|' < "$HIST_FILE" | sed 's/|$//')
		[ -n "$_HIST" ] && dbus set netwatch_ping_history="$_HIST" >/dev/null 2>&1
	fi
fi

RESP="{\"status\":\"${STATUS}\",\"results\":\"${RESULTS}\",\"time\":\"$(date '+%Y-%m-%d %H:%M:%S')\"}"
http_response "${RESP}"

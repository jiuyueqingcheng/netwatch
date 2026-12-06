#!/bin/sh
# netwatch_test.sh - Web 界面"立即检测"按钮调用, 立即 ping 一轮并返回 JSON
# 不改失败计数, 不触发重启, 只做一次实测
export KSROOT=/koolshare
source $KSROOT/scripts/base.sh
eval $(dbus export netwatch)

[ -z "$netwatch_targets" ] && netwatch_targets="223.5.5.5 114.114.114.114 8.8.8.8"
RESULTS=""
ONLINE=0
for target in $(echo "$netwatch_targets" | tr ',' ' '); do
	if ping -c 2 -W 2 "$target" >/dev/null 2>&1; then
		RESULTS="${RESULTS}${target}:OK "
		ONLINE=1
	else
		RESULTS="${RESULTS}${target}:FAIL "
	fi
done
STATUS="offline"
[ "$ONLINE" = "1" ] && STATUS="online"

RESP="{\"status\":\"${STATUS}\",\"results\":\"${RESULTS}\",\"time\":\"$(date '+%Y-%m-%d %H:%M:%S')\"}"
http_response "${RESP}"

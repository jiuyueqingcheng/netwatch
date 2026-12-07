#!/bin/sh
# netwatch_check.sh - 网络断线检测, 由 cru 每 N 分钟调用一次
# 平台: RT-AX88U / axhnd, 纯 shell, 无二进制
# 逻辑: ping 全部目标都失败才算一次失败; 连续失败 >= fail_times 才重启
# 防误重启: 开机 5 分钟内不检测; 重启冷却期内不重复重启; 每天最多重启 max_reboot 次
#
# 环境变量(仅供本地测试, 路由器上不要设置):
#   NETWATCH_ROOT=/tmp/netwatch-test  覆盖 /koolshare 根目录
#   NETWATCH_TEST_MODE=1              只记录"将要重启", 不真正执行 reboot

export KSROOT=${NETWATCH_ROOT:-/koolshare}
[ -f "$KSROOT/scripts/base.sh" ] && . "$KSROOT/scripts/base.sh"

CONF="$KSROOT/netwatch/netwatch.conf"
STATE_DIR="$KSROOT/netwatch"
STATE_FILE="$STATE_DIR/state"
LOG_FILE="$STATE_DIR/netwatch.log"

# 默认值, 与 Web 界面 / install.sh 的默认值保持一致
ENABLE=1
INTERVAL=1
FAIL_TIMES=3
COOLDOWN=30
MAX_REBOOT=3
TARGETS="223.5.5.5 114.114.114.114 8.8.8.8"

log_msg() {
	# $1: 消息
	local msg="$1"
	local ts
	ts=$(date "+%Y-%m-%d %H:%M:%S" 2>/dev/null)
	echo "[$ts] $msg" >> "$LOG_FILE" 2>/dev/null
	logger -t netwatch "$msg" 2>/dev/null
	# 日志只留最后 200 行, 防止占满 JFFS
	if [ -f "$LOG_FILE" ]; then
		tail -n 200 "$LOG_FILE" > "$LOG_FILE.tmp" 2>/dev/null && mv "$LOG_FILE.tmp" "$LOG_FILE" 2>/dev/null
	fi
}

# ---- 读配置 ----
if [ -f "$CONF" ]; then
	# 配置文件是 key=value, 只读白名单键, 防止注入
	while IFS='=' read -r k v; do
		case "$k" in
			enable) ENABLE="$v" ;;
			interval) INTERVAL="$v" ;;
			fail_times) FAIL_TIMES="$v" ;;
			cooldown) COOLDOWN="$v" ;;
			max_reboot) MAX_REBOOT="$v" ;;
			targets) TARGETS="$v" ;;
		esac
	done < "$CONF"
fi

# 数字校验, 非法值回落到默认
case "$FAIL_TIMES" in ''|*[!0-9]*) FAIL_TIMES=3 ;; esac
case "$COOLDOWN" in ''|*[!0-9]*) COOLDOWN=30 ;; esac
case "$MAX_REBOOT" in ''|*[!0-9]*) MAX_REBOOT=3 ;; esac
[ "$FAIL_TIMES" -lt 1 ] && FAIL_TIMES=1
[ "$FAIL_TIMES" -gt 10 ] && FAIL_TIMES=10
[ "$COOLDOWN" -lt 5 ] && COOLDOWN=5
[ "$MAX_REBOOT" -lt 1 ] && MAX_REBOOT=1

[ "$ENABLE" != "1" ] && exit 0

mkdir -p "$STATE_DIR" 2>/dev/null

# ---- 开机保护: uptime < 300 秒不检测, WAN 还没起来 ----
UPTIME=0
if [ -r /proc/uptime ]; then
	UPTIME=$(cut -d. -f1 /proc/uptime 2>/dev/null)
	case "$UPTIME" in ''|*[!0-9]*) UPTIME=0 ;; esac
fi
if [ "$UPTIME" -lt 300 ]; then
	exit 0
fi

# ---- 读状态 ----
FAIL_COUNT=0
LAST_REBOOT=0
REBOOT_TODAY=0
REBOOT_DATE=""
if [ -f "$STATE_FILE" ]; then
	while IFS='=' read -r k v; do
		case "$k" in
			fail_count) FAIL_COUNT="$v" ;;
			last_reboot) LAST_REBOOT="$v" ;;
			reboot_today) REBOOT_TODAY="$v" ;;
			reboot_date) REBOOT_DATE="$v" ;;
		esac
	done < "$STATE_FILE"
fi
case "$FAIL_COUNT" in ''|*[!0-9]*) FAIL_COUNT=0 ;; esac
case "$LAST_REBOOT" in ''|*[!0-9]*) LAST_REBOOT=0 ;; esac
case "$REBOOT_TODAY" in ''|*[!0-9]*) REBOOT_TODAY=0 ;; esac

TODAY=$(date "+%Y-%m-%d" 2>/dev/null)
NOW=$(date "+%s" 2>/dev/null)
[ -z "$NOW" ] && NOW=0
# 跨天清零今日重启计数
if [ "$REBOOT_DATE" != "$TODAY" ]; then
	REBOOT_TODAY=0
	REBOOT_DATE="$TODAY"
fi

save_state() {
	# $1: fail_count
	cat > "$STATE_FILE" <<EOF
fail_count=$1
last_reboot=$LAST_REBOOT
reboot_today=$REBOOT_TODAY
reboot_date=$REBOOT_DATE
last_check=$(date "+%Y-%m-%d %H:%M:%S" 2>/dev/null)
last_status=$LAST_STATUS
EOF
	# 记录最近五次 ping 值(时间 + 通的目标 + 毫秒; 失败记"全部超时"), 最新在前
	HIST_FILE="$STATE_DIR/ping_history"
	_NOWSTR=$(date "+%Y-%m-%d %H:%M:%S" 2>/dev/null)
	if [ "$LAST_STATUS" = "online" ] && [ -n "$PING_MS" ]; then
		_REC="$_NOWSTR $PING_TARGET ${PING_MS}ms"
	elif [ "$LAST_STATUS" = "online" ]; then
		_REC="$_NOWSTR $PING_TARGET 已连通"
	else
		_REC="$_NOWSTR 全部超时"
	fi
	{ echo "$_REC"; cat "$HIST_FILE" 2>/dev/null; } | head -n 5 > "$HIST_FILE.tmp" 2>/dev/null && mv "$HIST_FILE.tmp" "$HIST_FILE" 2>/dev/null
	# 同步到 dbus, 供 Web 界面显示(路由器上有 dbus 才执行)
	# Web 界面直接用 GET /_api/netwatch 读这些值, 不再走 POST 状态脚本,
	# 因为那条回路在这台路由器上一直没有返回。
	if [ -x /usr/bin/dbus ]; then
		dbus set netwatch_fail_count="$1" >/dev/null 2>&1
		dbus set netwatch_last_status="$LAST_STATUS" >/dev/null 2>&1
		dbus set netwatch_last_check="$(date "+%Y-%m-%d %H:%M:%S" 2>/dev/null)" >/dev/null 2>&1
		dbus set netwatch_reboot_today="$REBOOT_TODAY" >/dev/null 2>&1
		_WAN=$(nvram get wan0_ipaddr 2>/dev/null)
		[ -z "$_WAN" ] && _WAN=$(nvram get wan_ipaddr 2>/dev/null)
		[ -n "$_WAN" ] && dbus set netwatch_wan_ip="$_WAN" >/dev/null 2>&1
		_LOGTAIL=$(tail -n 3 "$LOG_FILE" 2>/dev/null | tr '\n' '|' | sed 's/|$//')
		[ -n "$_LOGTAIL" ] && dbus set netwatch_log_tail="$_LOGTAIL" >/dev/null 2>&1
		if [ -f "$HIST_FILE" ]; then
			_HIST=$(tr '\n' '|' < "$HIST_FILE" | sed 's/|$//')
			[ -n "$_HIST" ] && dbus set netwatch_ping_history="$_HIST" >/dev/null 2>&1
		fi
	fi
}

# ---- 检测: 任一目标 ping 通即在线, 同时记下它的延迟(ms) ----
ONLINE=0
FAILED_TARGETS=""
PING_MS=""
PING_TARGET=""
for target in $TARGETS; do
	# -c 2 发 2 个包, -W 2 每个包等 2 秒, 全部丢包才算该目标失败
	OUT=$(ping -c 2 -W 2 "$target" 2>/dev/null)
	if [ $? -eq 0 ]; then
		ONLINE=1
		PING_TARGET="$target"
		PING_MS=$(echo "$OUT" | grep -o "time=[0-9.]*" | head -n 1 | cut -d= -f2)
		break
	else
		FAILED_TARGETS="$FAILED_TARGETS $target"
	fi
done

if [ "$ONLINE" = "1" ]; then
	LAST_STATUS="online"
	if [ "$FAIL_COUNT" != "0" ]; then
		log_msg "网络恢复, 失败计数 $FAIL_COUNT -> 0"
	fi
	save_state 0
	exit 0
fi

# ---- 全部失败 ----
FAIL_COUNT=$((FAIL_COUNT + 1))
LAST_STATUS="offline"
log_msg "网络中断 ($FAIL_COUNT/$FAIL_TIMES), 目标均失败:$FAILED_TARGETS"
save_state "$FAIL_COUNT"

if [ "$FAIL_COUNT" -lt "$FAIL_TIMES" ]; then
	exit 0
fi

# ---- 达到阈值, 决定是否重启 ----
# 1. 冷却期: 上次重启不满 COOLDOWN 分钟, 不重启
if [ "$LAST_REBOOT" -gt 0 ] && [ "$NOW" -gt 0 ]; then
	ELAPSED_MIN=$(( (NOW - LAST_REBOOT) / 60 ))
	if [ "$ELAPSED_MIN" -lt "$COOLDOWN" ]; then
		log_msg "达到 $FAIL_TIMES 次失败, 但距上次重启仅 ${ELAPSED_MIN} 分钟(冷却 ${COOLDOWN} 分钟), 本次不重启"
		save_state 0
		exit 0
	fi
fi

# 2. 每日上限
if [ "$REBOOT_TODAY" -ge "$MAX_REBOOT" ]; then
	log_msg "达到 $FAIL_TIMES 次失败, 但今日已重启 $REBOOT_TODAY 次(上限 $MAX_REBOOT 次), 本次不重启"
	save_state 0
	exit 0
fi

# ---- 重启 ----
REBOOT_TODAY=$((REBOOT_TODAY + 1))
LAST_REBOOT=$NOW
LAST_STATUS="rebooting"
save_state 0
if [ -x /usr/bin/dbus ]; then
	dbus set netwatch_last_reboot="$(date "+%Y-%m-%d %H:%M:%S" 2>/dev/null)" >/dev/null 2>&1
	dbus set netwatch_reboot_today="$REBOOT_TODAY" >/dev/null 2>&1
fi
log_msg "网络连续中断 $FAIL_TIMES 次, 执行重启路由器(今日第 $REBOOT_TODAY 次)"
sync 2>/dev/null
sleep 2

if [ "$NETWATCH_TEST_MODE" = "1" ]; then
	echo "[dry-run] would reboot now" >> "$LOG_FILE"
	exit 0
fi
# Merlin / Asuswrt 的标准重启命令
reboot

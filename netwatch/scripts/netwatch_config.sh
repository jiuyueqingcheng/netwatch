#!/bin/sh
# netwatch_config.sh - 应用 Web 界面提交的配置, 管理 cru 定时任务
# 调用方式: 软件中心通过 /_api/ POST 调用, 参数在 $ACTION / dbus 里
#   ACTION=start  安装后 / 开机启动时调用
#   ACTION=stop   停用时调用
#   其他(无 ACTION)  Web 提交后调用, 末尾 http_response 返回提交 id
export KSROOT=/koolshare
. $KSROOT/scripts/base.sh
eval $(dbus export netwatch)

# 默认值(首次安装时 install.sh 已写入 dbus, 这里再兜底一次)
[ -z "$netwatch_enable" ] && netwatch_enable="0"
[ -z "$netwatch_interval" ] && netwatch_interval="1"
[ -z "$netwatch_fail_times" ] && netwatch_fail_times="3"
[ -z "$netwatch_cooldown" ] && netwatch_cooldown="30"
[ -z "$netwatch_max_reboot" ] && netwatch_max_reboot="3"
[ -z "$netwatch_targets" ] && netwatch_targets="223.5.5.5 114.114.114.114 8.8.8.8"

# 数字校验
case "$netwatch_interval" in 1|2|3|5|10) ;; *) netwatch_interval="1" ;; esac
case "$netwatch_fail_times" in ''|*[!0-9]*) netwatch_fail_times="3" ;; esac
case "$netwatch_cooldown" in ''|*[!0-9]*) netwatch_cooldown="30" ;; esac
case "$netwatch_max_reboot" in ''|*[!0-9]*) netwatch_max_reboot="3" ;; esac

# 目标只允许 IP / 域名, 去掉危险字符后写配置文件
CLEAN_TARGETS=$(echo "$netwatch_targets" | tr ',' ' ' | tr -s ' ' | sed 's/[^a-zA-Z0-9. -]//g')

mkdir -p $KSROOT/netwatch
cat > $KSROOT/netwatch/netwatch.conf <<EOF
enable=$netwatch_enable
interval=$netwatch_interval
fail_times=$netwatch_fail_times
cooldown=$netwatch_cooldown
max_reboot=$netwatch_max_reboot
targets=$CLEAN_TARGETS
EOF

apply_cru() {
	# 先清旧任务, 再按新配置加
	cru d netwatch >/dev/null 2>&1
	if [ "$netwatch_enable" = "1" ]; then
		cru a netwatch "*/$netwatch_interval * * * * /koolshare/scripts/netwatch_check.sh"
		logger -t netwatch "已启用, 每 ${netwatch_interval} 分钟检测一次, 连续失败 ${netwatch_fail_times} 次后重启"
	else
		logger -t netwatch "已停用"
		# 手动关闭时把失败计数清零, 免得下次开启时用旧计数立刻重启
		if [ -f "$KSROOT/netwatch/state" ]; then
			sed -i 's/^fail_count=.*/fail_count=0/' "$KSROOT/netwatch/state" 2>/dev/null
		fi
		if command -v dbus >/dev/null 2>&1; then
			dbus set netwatch_fail_count="0" >/dev/null 2>&1
		fi
	fi
}

case $ACTION in
start)
	apply_cru
	;;
stop)
	cru d netwatch >/dev/null 2>&1
	;;
*)
	apply_cru
	http_response "$1"
	;;
esac

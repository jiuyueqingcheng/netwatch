#!/bin/sh
# netwatch install.sh - RT-AX88U / axhnd 专用
# 改编自 koolshare/rogsoft floatip 的 install.sh 结构, 只保留本插件需要的部分
source /koolshare/scripts/base.sh
alias echo_date='echo:'
MODEL=
UI_TYPE=ASUSWRT
FW_TYPE_CODE=
FW_TYPE_NAME=
DIR=$(cd $(dirname $0); pwd)
module=${DIR##*/}

get_model(){
local ODMPID=$(nvram get odmpid)
local PRODUCTID=$(nvram get productid)
if [ -n "${ODMPID}"];then
MODEL="${ODMPID}"
else
MODEL="${PRODUCTID}"
fi
}

get_fw_type() {
local KS_TAG=$(nvram get extendno|grep koolshare)
if [ -d "/koolshare"];then
if [ -n "${KS_TAG}"];then
FW_TYPE_CODE="2"
FW_TYPE_NAME="koolshare官改固件"
else
FW_TYPE_CODE="4"
FW_TYPE_NAME="koolshare梅林改版固件"
fi
else
if [ "$(uname -o|grep Merlin)"];then
FW_TYPE_CODE="3"
FW_TYPE_NAME="梅林原版固件"
else
FW_TYPE_CODE="1"
FW_TYPE_NAME="华硕官方固件"
fi
fi
}

platform_test(){
local LINUX_VER=$(uname -r|awk -F"." '{print $1$2}')
# RT-AX88U: BCM4908, axhnd, 内核 4.1.51, uname -m = aarch64
# 要求: 有 /koolshare + skipd + 内核 >= 4.1, 且机型为 RT-AX88U
if [ -d "/koolshare" -a -f "/usr/bin/skipd" -a "${LINUX_VER}" -ge "41" -a "${MODEL}" = "RT-AX88U"];then
echo_date 机型："${MODEL} ${FW_TYPE_NAME} 符合安装要求，开始安装插件！"
else
exit_install 1
fi
}

get_ui_type(){
# RT-AX88U 只有 ASUSWRT 皮肤, 不需要 ROG/TUF 分支
UI_TYPE="ASUSWRT"
}

exit_install(){
local state=$1
case $state in
1)
echo_date "本插件为 RT-AX88U (axhnd / BCM4908) 专用！"
echo_date "你的机型是 ${MODEL}，固件平台不能安装！！!"
echo_date "退出安装！"
rm -rf /tmp/${module}* >/dev/null 2>&1
exit 1
;;
0|*)
rm -rf /tmp/${module}* >/dev/null 2>&1
exit 0
;;
esac
}

install_ui(){
get_ui_type
echo_date "安装ASUSWRT皮肤！"
sed -i '/rogcss/d' /koolshare/webs/Module_${module}.asp >/dev/null 2>&1
}

install_now(){
local TITLE="网络断线重启"
local DESCR="检测网络中断, 自动重启路由器"
local PLVER=$(cat ${DIR}/version)

local ENABLE=$(dbus get ${module}_enable)
cru d ${module} >/dev/null 2>&1

find /koolshare/init.d/ -name "*${module}*"|xargs rm -rf >/dev/null 2>&1

echo_date "安装插件相关文件..."
cd /tmp
cp -rf /tmp/${module}/res/* /koolshare/res/
cp -rf /tmp/${module}/scripts/* /koolshare/scripts/
cp -rf /tmp/${module}/webs/* /koolshare/webs/
cp -rf /tmp/${module}/uninstall.sh /koolshare/scripts/uninstall_${module}.sh
mkdir -p /koolshare/netwatch

chmod 755 /koolshare/scripts/${module}_*.sh >/dev/null 2>&1

if [! -L "/koolshare/init.d/S70${module}.sh" -a -f "/koolshare/scripts/${module}_config.sh"];then
ln -sf /koolshare/scripts/${module}_config.sh /koolshare/init.d/S70${module}.sh
fi

install_ui

echo_date "设置插件默认参数..."
# 只在首次安装(无旧值)时写默认, 升级时保留用户已改的值
[ -z "$(dbus get ${module}_enable)"] && dbus set ${module}_enable="0"
[ -z "$(dbus get ${module}_interval)"] && dbus set ${module}_interval="1"
[ -z "$(dbus get ${module}_fail_times)"] && dbus set ${module}_fail_times="3"
[ -z "$(dbus get ${module}_cooldown)"] && dbus set ${module}_cooldown="30"
[ -z "$(dbus get ${module}_max_reboot)"] && dbus set ${module}_max_reboot="3"
[ -z "$(dbus get ${module}_targets)"] && dbus set ${module}_targets="223.5.5.5 114.114.114.114 8.8.8.8"
dbus set ${module}_title="$TITLE"
dbus set ${module}_version="${PLVER}"
dbus set softcenter_module_${module}_version="${PLVER}"
dbus set softcenter_module_${module}_install="1"
dbus set softcenter_module_${module}_name="${module}"
dbus set softcenter_module_${module}_title="${TITLE}"
dbus set softcenter_module_${module}_description="${DESCR}"

# 写一份配置文件, 供 cru 调用的检测脚本直接读
sh /koolshare/scripts/${module}_config.sh start

echo_date "${TITLE}插件安装完毕！默认是关闭的, 请在插件页面打开开关再提交。"
exit_install
}

install(){
get_model
get_fw_type
platform_test
install_now
}

install

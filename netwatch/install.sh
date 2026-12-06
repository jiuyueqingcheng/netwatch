#!/bin/sh
# netwatch install.sh - RT-AX88U / axhnd
# Adapted from koolshare/rogsoft floatip install.sh structure.
# NOTE: do NOT define a function named echo_date here.
# /koolshare/scripts/base.sh already defines echo_date as an alias,
# and a function definition with the same name gets alias-expanded
# to a syntax error (line 8: unexpected "(") on the router.
# Use nw_log instead. Every [ test ] has a space before ] - BusyBox [ requires it.
. /koolshare/scripts/base.sh

nw_log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

MODEL=
UI_TYPE=ASUSWRT
FW_TYPE_CODE=
FW_TYPE_NAME=
DIR=$(cd $(dirname $0); pwd)
module=${DIR##*/}

get_model() {
  local ODMPID=$(nvram get odmpid)
  local PRODUCTID=$(nvram get productid)
  if [ -n "${ODMPID}" ]; then
    MODEL="${ODMPID}"
  else
    MODEL="${PRODUCTID}"
  fi
}

get_fw_type() {
  local KS_TAG=$(nvram get extendno | grep koolshare)
  if [ -d "/koolshare" ]; then
    if [ -n "${KS_TAG}" ]; then
      FW_TYPE_CODE="2"
      FW_TYPE_NAME="koolshare官改固件"
    else
      FW_TYPE_CODE="4"
      FW_TYPE_NAME="koolshare梅林改版固件"
    fi
  else
    if [ "$(uname -o | grep Merlin)" ]; then
      FW_TYPE_CODE="3"
      FW_TYPE_NAME="梅林原版固件"
    else
      FW_TYPE_CODE="1"
      FW_TYPE_NAME="华硕官方固件"
    fi
  fi
}

platform_test() {
  local LINUX_VER=$(uname -r | awk -F"." '{print $1$2}')
  # RT-AX88U: BCM4908, axhnd, kernel 4.1.51, uname -m = aarch64
  if [ -d "/koolshare" ] && [ -f "/usr/bin/skipd" ] && [ "${LINUX_VER}" -ge "41" ] && [ "${MODEL}" = "RT-AX88U" ]; then
    nw_log "机型: ${MODEL} ${FW_TYPE_NAME} 符合安装要求, 开始安装插件!"
  else
    exit_install 1
  fi
}

get_ui_type() {
  # RT-AX88U only has ASUSWRT skin, no ROG/TUF branch needed
  UI_TYPE="ASUSWRT"
}

exit_install() {
  local state=$1
  case $state in
    1)
      nw_log "本插件为 RT-AX88U (axhnd / BCM4908) 专用!"
      nw_log "你的机型是 ${MODEL}, 固件平台不能安装!"
      nw_log "退出安装!"
      rm -rf /tmp/${module}* >/dev/null 2>&1
      exit 1
      ;;
    0|*)
      rm -rf /tmp/${module}* >/dev/null 2>&1
      exit 0
      ;;
  esac
}

install_ui() {
  get_ui_type
  nw_log "安装ASUSWRT皮肤!"
  sed -i '/rogcss/d' /koolshare/webs/Module_${module}.asp >/dev/null 2>&1
}

install_now() {
  local TITLE="网络断线重启"
  local DESCR="检测网络中断, 自动重启路由器"
  local PLVER=$(cat ${DIR}/version)

  local ENABLE=$(dbus get ${module}_enable)
  cru d ${module} >/dev/null 2>&1

  find /koolshare/init.d/ -name "*${module}*" | xargs rm -rf >/dev/null 2>&1

  nw_log "安装插件相关文件..."
  cd /tmp
  cp -rf /tmp/${module}/res/* /koolshare/res/
  cp -rf /tmp/${module}/scripts/* /koolshare/scripts/
  cp -rf /tmp/${module}/webs/* /koolshare/webs/
  cp -rf /tmp/${module}/uninstall.sh /koolshare/scripts/uninstall_${module}.sh
  mkdir -p /koolshare/netwatch

  chmod 755 /koolshare/scripts/${module}_*.sh >/dev/null 2>&1

  if [ ! -L "/koolshare/init.d/S70${module}.sh" ] && [ -f "/koolshare/scripts/${module}_config.sh" ]; then
    ln -sf /koolshare/scripts/${module}_config.sh /koolshare/init.d/S70${module}.sh
  fi

  install_ui

  nw_log "设置插件默认参数..."
  # Only write defaults on first install, keep user values on upgrade
  if [ -z "$(dbus get ${module}_enable)" ]; then dbus set ${module}_enable="0"; fi
  if [ -z "$(dbus get ${module}_interval)" ]; then dbus set ${module}_interval="1"; fi
  if [ -z "$(dbus get ${module}_fail_times)" ]; then dbus set ${module}_fail_times="3"; fi
  if [ -z "$(dbus get ${module}_cooldown)" ]; then dbus set ${module}_cooldown="30"; fi
  if [ -z "$(dbus get ${module}_max_reboot)" ]; then dbus set ${module}_max_reboot="3"; fi
  if [ -z "$(dbus get ${module}_targets)" ]; then dbus set ${module}_targets="223.5.5.5 114.114.114.114 8.8.8.8"; fi
  dbus set ${module}_title="$TITLE"
  dbus set ${module}_version="${PLVER}"
  dbus set softcenter_module_${module}_version="${PLVER}"
  dbus set softcenter_module_${module}_install="1"
  dbus set softcenter_module_${module}_name="${module}"
  dbus set softcenter_module_${module}_title="${TITLE}"
  dbus set softcenter_module_${module}_description="${DESCR}"

  # Write config file for the cru check script
  sh /koolshare/scripts/${module}_config.sh start

  nw_log "${TITLE}插件安装完毕! 默认是关闭的, 请在插件页面打开开关再提交."
  exit_install
}

install() {
  get_model
  get_fw_type
  platform_test
  install_now
}

install

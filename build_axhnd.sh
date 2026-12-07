#!/bin/sh
# build_axhnd.sh - 为 RT-AX88U (axhnd) 打包 netwatch 离线安装包
# 用法: 在 netwatch-plugin 目录下执行 ./build_axhnd.sh
# 产物: netwatch.tar.gz + version + config.json.js
# 说明: 仿照 koolshare/rogsoft 的 build_base.sh do_build_result,
#       但不需要克隆整个 rogsoft 仓库, 本地即可打包。
#       纯 shell 插件, 不需要交叉编译工具链。
set -e
MODULE="netwatch"
VERSION="1.0.9"
TITLE="网络断线重启"
DESCRIPTION="检测网络中断, 自动重启路由器"
HOME_URL="Module_netwatch.asp"
TAGS="网络"
AUTHOR="Muse"
LINK=""
CHANGELOG="新增最近五次 Ping 显示: 每次检测记下时间/通的目标/延迟(ms), 插件页新增一行展示最近 5 条(失败记全部超时); 检测脚本解析 ping 输出的 time= 值, 历史存 ping_history 文件并同步 dbus"

DIR=$(cd "$(dirname "$0")" && pwd)
cd "$DIR"

# 版本号写入包内
printf "%s\n" "$VERSION" > ${MODULE}/version
# 平台标记文件: 离线安装脚本 ks_tar_install.sh 第 13 步会 grep .valid,
# AX88U 的 VALID_STRING 是 hnd, 没有这个文件会报"不是 hnd 平台的离线包"
printf "hnd\naxhnd\n" > ${MODULE}/.valid
rm -f ${MODULE}.tar.gz

tar -zcf ${MODULE}.tar.gz ${MODULE}
MD5=$(md5sum ${MODULE}.tar.gz | awk '{print $1}')
printf "%s\n%s\n" "$VERSION" "$MD5" > version

DATE=$(date +%Y-%m-%d_%H:%M:%S)
cat > config.json.js <<EOF
{
    "author": "$AUTHOR",
    "build_date": "$DATE",
    "changelog": "$CHANGELOG",
    "description": "$DESCRIPTION",
    "home_url": "$HOME_URL",
    "link": "$LINK",
    "md5": "$MD5",
    "module": "$MODULE",
    "tags": "$TAGS",
    "title": "$TITLE",
    "version": "$VERSION"
}
EOF

echo "打包完成:"
ls -lh ${MODULE}.tar.gz
cat version
cat config.json.js
echo ""
echo "离线安装: 软件中心 -> 离线安装 -> 选择 netwatch.tar.gz"

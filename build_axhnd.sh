#!/bin/sh
# build_axhnd.sh - 为 RT-AX88U (axhnd) 打包 netwatch 离线安装包
# 用法: 在 netwatch-plugin 目录下执行 ./build_axhnd.sh
# 产物: netwatch.tar.gz + version + config.json.js
# 说明: 仿照 koolshare/rogsoft 的 build_base.sh do_build_result,
#       但不需要克隆整个 rogsoft 仓库, 本地即可打包。
#       纯 shell 插件, 不需要交叉编译工具链。
set -e
MODULE="netwatch"
VERSION="1.0.8"
TITLE="网络断线重启"
DESCRIPTION="检测网络中断, 自动重启路由器"
HOME_URL="Module_netwatch.asp"
TAGS="网络"
AUTHOR="Muse"
LINK=""
CHANGELOG="修复状态不显示: 这台 Merlin 的 /bin/sh 没有 command 内建命令, command -v dbus 恒失败(127), dbus 同步分支从未执行; 改用 [ -x /usr/bin/dbus ] 判断(check/config/test 共 4 处)"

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

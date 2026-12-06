{
    "author": "Muse",
    "build_date": "2026-12-07_00:51:14",
    "changelog": "修复状态不显示: 这台 Merlin 的 /bin/sh 没有 command 内建命令, command -v dbus 恒失败(127), dbus 同步分支从未执行; 改用 [ -x /usr/bin/dbus ] 判断(check/config/test 共 4 处)",
    "description": "检测网络中断, 自动重启路由器",
    "home_url": "Module_netwatch.asp",
    "link": "",
    "md5": "d555c62a6ec2d0f0d07843abe9f41ffd",
    "module": "netwatch",
    "tags": "网络",
    "title": "网络断线重启",
    "version": "1.0.8"
}

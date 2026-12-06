# netwatch — 网络断线重启插件

为 **华硕 RT-AX88U** 开发的 KoolCenter / Koolshare 软件中心插件。
检测到网络中断后，自动重启路由器。

## 平台确认（已按你的机型核对）

| 项目 | 值 |
|---|---|
| 机型 | ASUS RT-AX88U |
| CPU | Broadcom BCM4908 |
| 平台 | **axhnd** |
| 架构 | ARMv8 / aarch64（`uname -m`） |
| 内核 | 4.1.51 |
| 梅林源码目录 | `release/src-rt-5.02axhnd`，`make rt-ax88u` |
| 软件中心 | KoolCenter / rogsoft，hnd / axhnd / axhnd.675x 系列 |

依据：fancyss / rogsoft 机型表写明 RT-AX88U 为梅改 `axhnd`、BCM4908、ARMV8、4.1.51；Merlin 编译文档中 RT-AX88U 同样在 `src-rt-5.02axhnd` 下编译。

注意：**不要把这个包用在 RT-AX88U Pro 上**，Pro 是另一平台；也不要用在 arm / mtk / ipq 机型上。`install.sh` 会校验 `nvram get productid` 是否为 `RT-AX88U`，不是就拒绝安装。

本插件是纯 shell，无二进制文件，所以不需要 axhnd 交叉工具链，打包在任意 Linux / macOS 上都能做。

## 功能与防误重启设计

- 每 N 分钟（默认 1 分钟）用 `cru` 调用一次检测脚本。
- 检测目标默认 `223.5.5.5 114.114.114.114 8.8.8.8`，**任一 ping 通即算在线**，三个全失败才算一次失败。避免单目标抖动、单 DNS 故障导致误重启。
- 连续失败达到设定次数（默认 3 次，约 3 分钟断网）才重启，不是失败一次就重启。
- 三重保护：
  1. 开机 5 分钟内不检测（WAN 还没起来）；
  2. 重启冷却期（默认 30 分钟）内不再重启；
  3. 每天最多重启（默认 3 次），超了只记日志、不重启。
- 重启前写日志 + `sync`，日志在 `/koolshare/netwatch/netwatch.log`，也进系统日志（`logger -t netwatch`）。

## 文件结构

```
netwatch-plugin/
├── README.md                  本文件
├── build_axhnd.sh             打包脚本（本地执行，生成离线包）
├── config.json.js             打包后生成（软件中心用）
├── version                    打包后生成：版本 + md5
├── netwatch.tar.gz            打包后生成：离线安装包
└── netwatch/                  插件源码（打包进 tar.gz 的内容）
    ├── version
    ├── .valid                 平台标记文件, 内容 hnd/axhnd; 离线安装脚本 ks_tar_install.sh 会 grep 它, 缺了会报"不是 hnd 平台的离线包"
    ├── install.sh             安装：校验机型/平台、复制文件、写 dbus 默认值、挂 init.d
    ├── uninstall.sh           卸载：清 cru、删文件、清 dbus
    ├── res/icon-netwatch.png
    ├── scripts/
    │   ├── netwatch_config.sh  应用 Web 配置、写 netwatch.conf、管理 cru
    │   ├── netwatch_check.sh   核心检测：ping → 计数 → 冷却/上限判断 → reboot
    │   ├── netwatch_status.sh  Web 轮询：状态/上次检测/WAN IP/今日重启/日志
    │   └── netwatch_test.sh    Web“立即检测”：只测一轮，不改计数、不重启
    └── webs/Module_netwatch.asp  Web 界面
```

安装后路由器上的位置：

```
/koolshare/scripts/netwatch_*.sh
/koolshare/scripts/uninstall_netwatch.sh
/koolshare/webs/Module_netwatch.asp
/koolshare/res/icon-netwatch.png
/koolshare/init.d/S70netwatch.sh  -> /koolshare/scripts/netwatch_config.sh
/koolshare/netwatch/netwatch.conf  配置（enable/interval/fail_times/cooldown/max_reboot/targets）
/koolshare/netwatch/state          状态（fail_count/last_reboot/reboot_today/last_check/last_status）
/koolshare/netwatch/netwatch.log   日志（只留最后 200 行）
```

dbus 键（`dbus list netwatch_` 可看）：

```
netwatch_enable        0/1，默认 0（装完先别急着开，先点“立即检测”）
netwatch_interval      1/2/3/5/10 分钟，默认 1
netwatch_fail_times    1-10，默认 3
netwatch_cooldown      分钟，默认 30
netwatch_max_reboot    次/天，默认 3
netwatch_targets       默认 223.5.5.5 114.114.114.114 8.8.8.8
```

## 打包

```bash
cd netwatch-plugin
chmod +x build_axhnd.sh
./build_axhnd.sh
# 产物: netwatch.tar.gz、version、config.json.js
```

## 安装（离线安装）

1. 浏览器进路由器 → 软件中心 → 离线安装 → 选择 `netwatch.tar.gz` → 安装。
2. 装完进插件页面「网络断线重启」，先点 **立即检测**，看三个目标是否都通。
3. 确认无误后打开开关，改好参数，点 **提交**。
4. 提交后 `cru l` 应能看到一条 `netwatch` 任务，例如：
   ```
   */1 * * * * /koolshare/scripts/netwatch_check.sh
   ```

也可以 SSH 手动装（仅调试用）：把 `netwatch.tar.gz` 传到 `/tmp`，解压后执行里面的 `install.sh`。

## 验证（SSH）

```bash
# 机型 / 平台
nvram get productid; nvram get odmpid; uname -m; uname -r
# 应为 RT-AX88U / aarch64 / 4.1.x

# 定时任务在不在
cru l | grep netwatch

# 手动跑一次检测（不重启，只看日志）
sh /koolshare/scripts/netwatch_check.sh
cat /koolshare/netwatch/netwatch.log
cat /koolshare/netwatch/state

# 看系统日志
grep netwatch /tmp/syslog.log 2>/dev/null || logread 2>/dev/null | grep netwatch
```

想模拟断网触发：先把 `fail_times` 改成 1、把目标改成一个不存在的内网 IP（如 `192.0.2.1`），提交，等一分钟看它是否重启；**测完务必改回默认目标和 fail_times=3**，否则真断网一次就重启。

## 卸载

软件中心里卸载即可；卸载脚本会清 `cru`、删文件、删 `/koolshare/netwatch`、清 `netwatch_*` 的 dbus 键。

## 已知限制

- 只判断“能不能 ping 通外网”，不判断带宽、丢包率、DNS 是否正常；ping 通但网页打不开的情况不会触发重启。
- 如果光猫 / 上行本身断电、运营商大面积断网，重启路由器也修不好，插件只会按冷却 + 每日上限克制地尝试，不会无限重启。
- 重启是整机 `reboot`，Wi-Fi、LAN 都会中断 1-2 分钟，正在下载 / 通话时会断。
- v1.0.8 修复：这台 Merlin 的 `/bin/sh` 没有 `command` 内建命令，`command -v dbus` 永远失败（127），检测脚本的 dbus 同步分支从未执行，状态一直卡在“获取中...”。已改成 `[ -x /usr/bin/dbus ]` 判断；写插件脚本时不要用 `command -v`。

## 手动开启 / 关闭（v1.0.4 新增）

Web 界面：插件页「手动控制」一行，点「手动开启」或「手动关闭」，立即生效，不用再点「提交」；页面上会显示当前是已开启还是已关闭。

SSH：
```bash
sh /koolshare/scripts/netwatch_toggle.sh on   # 手动开启
sh /koolshare/scripts/netwatch_toggle.sh off  # 手动关闭
```

关闭时会把失败计数清零，免得下次开启时用旧计数立刻重启。

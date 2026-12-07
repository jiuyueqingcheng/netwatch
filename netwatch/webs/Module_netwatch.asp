<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
<meta http-equiv="X-UA-Compatible" content="IE=Edge"/>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<meta HTTP-EQUIV="Pragma" CONTENT="no-cache"/>
<meta HTTP-EQUIV="Expires" CONTENT="-1"/>
<link rel="shortcut icon" href="images/favicon.png"/>
<link rel="icon" href="images/favicon.png"/>
<title>软件中心 - 网络断线重启</title>
<link rel="stylesheet" type="text/css" href="index_style.css"/>
<link rel="stylesheet" type="text/css" href="form_style.css"/>
<link rel="stylesheet" type="text/css" href="usp_style.css"/>
<link rel="stylesheet" type="text/css" href="/res/softcenter.css">
<style type="text/css">
/* netwatch 开关: 仿 Mihomo 样式, 蓝色圆角拨动开关 + 黄色版本字 */
.nw-toggle{display:inline-block;vertical-align:middle;width:52px;height:28px;border-radius:14px;background:#8a9a9a;position:relative;cursor:pointer;transition:background .2s;}
.nw-toggle.on{background:#2196f3;}
.nw-toggle .nw-knob{position:absolute;top:2px;left:2px;width:24px;height:24px;border-radius:50%;background:#fff;transition:left .2s;box-shadow:0 1px 3px rgba(0,0,0,.4);}
.nw-toggle.on .nw-knob{left:26px;}
.nw-version{color:#ffd700;font-size:14px;margin-left:18px;vertical-align:middle;}
</style>
<script type="text/javascript" src="/js/jquery.js"></script>
<script type="text/javascript" src="/state.js"></script>
<script type="text/javascript" src="/popup.js"></script>
<script type="text/javascript" src="/general.js"></script>
<script type="text/javascript" src="/res/softcenter.js"></script>
<script>
var db_netwatch = {};
function init() {
	show_menu(menu_hook);
	get_dbus_data();
	get_run_status();
}
function get_dbus_data() {
	$.ajax({
		type: "GET",
		url: "/_api/netwatch",
		dataType: "json",
		async: false,
		success: function(data) {
			db_netwatch = data.result[0];
			conf_to_obj();
		}
	});
}
function get_run_status() {
	// 状态直接用 GET /_api/netwatch 读 dbus, 这条路在路由器上是通的
	// (设置就是这么读出来的); 不再调 netwatch_status.sh 的 POST 回路,
	// 那条回路在这台路由器上一直没有返回, 状态就永远卡在"获取中..."。
	// 检测脚本每次跑完都会把状态/上次检测/WAN IP/日志写进 dbus。
	$.ajax({
		type: "GET",
		url: "/_api/netwatch",
		dataType: "json",
		success: function(data) {
			try {
				var result = (data.result && data.result[0]) || {};
				var st = result["netwatch_last_status"] || "unknown";
				var s = st == "online" ? "网络正常" : st == "offline" ? "网络中断(累计失败 " + (result["netwatch_fail_count"] || "0") + " 次)" : st == "rebooting" ? "正在重启" : "未检测";
				E("status").innerHTML = s;
				setToggleState(result["netwatch_enable"] == "1" ? "1" : "0");
				E("netwatch_last_check").innerHTML = result["netwatch_last_check"] || "-";
				E("netwatch_wan_ip").innerHTML = result["netwatch_wan_ip"] || "-";
				E("netwatch_reboot_today").innerHTML = result["netwatch_reboot_today"] || "0";
				E("netwatch_log").innerHTML = (result["netwatch_log_tail"] || "-").replace(/\|/g, "<br>");
				E("netwatch_ping_history").innerHTML = (result["netwatch_ping_history"] || "-").replace(/\|/g, "<br>");
			} catch (e) {
				// 解析失败也不停轮询, 下次再试
			}
			setTimeout("get_run_status();", 10000);
		},
		error: function(response) {
			setTimeout("get_run_status();", 5000);
		}
	});
}
function setToggleState(v) {
	E("netwatch_enable").value = v;
	var tgl = E("netwatch_toggle");
	if (tgl) {
		if (v == "1") { tgl.className = "nw-toggle on"; } else { tgl.className = "nw-toggle"; }
	}
}
function conf_to_obj() {
	setToggleState(db_netwatch["netwatch_enable"] == "1" ? "1" : "0");
	E("netwatch_interval").value = db_netwatch["netwatch_interval"] || "1";
	E("netwatch_fail_times").value = db_netwatch["netwatch_fail_times"] || "3";
	E("netwatch_cooldown").value = db_netwatch["netwatch_cooldown"] || "30";
	E("netwatch_max_reboot").value = db_netwatch["netwatch_max_reboot"] || "3";
	E("netwatch_targets").value = db_netwatch["netwatch_targets"] || "223.5.5.5 114.114.114.114 8.8.8.8";
}
function onSubmitCtrl(forceEnable, silent) {
	if (forceEnable == "1" || forceEnable == "0") {
		db_netwatch["netwatch_enable"] = forceEnable;
		setToggleState(forceEnable);
	} else {
		db_netwatch["netwatch_enable"] = E("netwatch_enable").value;
	}
	db_netwatch["netwatch_interval"] = E("netwatch_interval").value;
	db_netwatch["netwatch_fail_times"] = E("netwatch_fail_times").value;
	db_netwatch["netwatch_cooldown"] = E("netwatch_cooldown").value;
	db_netwatch["netwatch_max_reboot"] = E("netwatch_max_reboot").value;
	db_netwatch["netwatch_targets"] = E("netwatch_targets").value;
	var id = parseInt(Math.random() * 100000000);
	var postData = {"id": id, "method": "netwatch_config.sh", "params":[], "fields": db_netwatch};
	$.ajax({
		url: "/_api/",
		cache: false,
		type: "POST",
		dataType: "json",
		data: JSON.stringify(postData),
		success: function(response) {
			if (response.result == id) {
				if (!silent) {
					if (forceEnable == "1") {
						alert("已开启！");
					} else if (forceEnable == "0") {
						alert("已关闭！");
					} else {
						alert("提交成功！");
					}
				}
				setTimeout("refreshpage();", 500);
			} else {
				alert("提交失败！错误代码：" + response.result);
			}
		}
	});
}
function onToggleCtrl() {
	var cur = E("netwatch_enable").value == "1" ? "1" : "0";
	var next = cur == "1" ? "0" : "1";
	setToggleState(next);
	onSubmitCtrl(next, true);
}
function onTestCtrl() {
	var id = parseInt(Math.random() * 100000000);
	var postData = {"id": id, "method": "netwatch_test.sh", "params":[], "fields": ""};
	$.ajax({
		url: "/_api/",
		cache: false,
		type: "POST",
		dataType: "json",
		data: JSON.stringify(postData),
		success: function(response) {
			try {
				var result = (typeof response.result == "string") ? JSON.parse(response.result) : response.result;
				alert("检测时间: " + result.time + "\n结果: " + result.status + "\n" + result.results);
			} catch (e) {
				alert("检测返回解析失败, 请看插件日志。");
			}
		}
	});
}
function menu_hook() {
	tabtitle[tabtitle.length - 1] = new Array("", "网络断线重启", "__INHERIT__");
	tablink[tablink.length - 1] = new Array("", "Module_netwatch.asp", "NULL");
}
function reload_Soft_Center() {
	location.href = "/Module_Softcenter.asp";
}
</script>
</head>
<body id="app" skin="ASUSWRT" onload="init();">
	<div id="TopBanner"></div>
	<div id="Loading" class="popup_bg"></div>
	<table class="content" align="center" cellpadding="0" cellspacing="0">
		<tr>
			<td width="17">&nbsp;</td>
			<td valign="top" width="202">
				<div id="mainMenu"></div>
				<div id="subMenu"></div>
			</td>
			<td valign="top">
				<div id="tabMenu" class="submenuBlock"></div>
				<table width="98%" border="0" align="left" cellpadding="0" cellspacing="0">
					<tr>
						<td align="left" valign="top">
							<table width="760px" border="0" cellpadding="5" cellspacing="0" bordercolor="#6b8fa3" class="FormTitle" id="FormTitle">
								<tr>
									<td bgcolor="#4D595D" colspan="3" valign="top" style="border-radius: 8px">
										<div>&nbsp;</div>
										<div class="formfonttitle">软件中心 - 网络断线重启</div>
										<div style="float:right; width:15px; height:25px;margin-top:-20px">
											<img id="return_btn" onclick="reload_Soft_Center();" align="right" style="cursor:pointer;position:absolute;margin-left:-30px;margin-top:-25px;" title="返回软件中心" src="/images/backprev.png" onMouseOver="this.src='/images/backprevclick.png'" onMouseOut="this.src='/images/backprev.png'"></img>
										</div>
										<div style="margin:30px 0 10px 5px;" class="splitLine"></div>
										<div class="SimpleNote">
											<li>每 N 分钟 ping 检测目标, 任一目标通即算在线; 全部失败连续达到设定次数后自动重启路由器。</li>
											<li>插件开关: 点一下拨动开关立即生效, 不用再点提交; 也可以 SSH 执行 sh /koolshare/scripts/netwatch_toggle.sh on|off。</li>
											<li>防误重启: 开机 5 分钟内不检测; 冷却期内不重复重启; 每天有重启次数上限。</li>
											<li>仅适用于 RT-AX88U (axhnd), 纯 shell 实现, 无二进制文件。</li>
										</div>
										<input type="hidden" id="netwatch_enable" value="0">
										<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable">
											<thead>
												<tr>
													<td colspan="2">开关</td>
												</tr>
											</thead>
											<tr>
												<th>插件开关</th>
												<td style="background:#2e444a;">
													<div id="netwatch_toggle" class="nw-toggle" onclick="onToggleCtrl()"><div class="nw-knob"></div></div>
													<span class="nw-version">版本：1.0.9</span>
												</td>
											</tr>
											<tr>
												<th>插件内核</th>
												<td style="background:#2e444a;"><span class="nw-version">netwatch 1.0.9</span></td>
											</tr>
										</table>
										<table width="100%" border="1" align="center" cellpadding="4" cellspacing="0" bordercolor="#6b8fa3" class="FormTable">
											<thead>
												<tr>
													<td colspan="2">网络断线重启 - 设置</td>
												</tr>
											</thead>
											<tr>
												<th>运行状态</th>
												<td><span id="status">获取中...</span></td>
											</tr>
											<tr>
												<th>WAN IP</th>
												<td><span id="netwatch_wan_ip">-</span></td>
											</tr>
											<tr>
												<th>上次检测</th>
												<td><span id="netwatch_last_check">-</span></td>
											</tr>
											<tr>
												<th>今日已重启</th>
												<td><span id="netwatch_reboot_today">0</span> 次</td>
											</tr>
											<tr>
												<th>检测间隔(分钟)</th>
												<td>
													<select id="netwatch_interval" class="input_option">
														<option value="1">1 分钟</option>
														<option value="2">2 分钟</option>
														<option value="3">3 分钟</option>
														<option value="5">5 分钟</option>
														<option value="10">10 分钟</option>
													</select>
												</td>
											</tr>
											<tr>
												<th>连续失败几次后重启</th>
												<td><input style="width:120px;" type="text" class="input_ss_table" id="netwatch_fail_times" maxlength="2" value="3"> 次 (1-10, 默认 3, 即约 3 分钟断网后重启)</td>
											</tr>
											<tr>
												<th>重启冷却(分钟)</th>
												<td><input style="width:120px;" type="text" class="input_ss_table" id="netwatch_cooldown" maxlength="3" value="30"> 分钟 (默认 30, 冷却期内不再重启)</td>
											</tr>
											<tr>
												<th>每天最多重启</th>
												<td><input style="width:120px;" type="text" class="input_ss_table" id="netwatch_max_reboot" maxlength="2" value="3"> 次 (默认 3)</td>
											</tr>
											<tr>
												<th>检测目标</th>
												<td><input style="width:300px;" type="text" class="input_ss_table" id="netwatch_targets" maxlength="200" value="223.5.5.5 114.114.114.114 8.8.8.8"><br>空格分隔, 任一通即在线。建议保留国内 DNS, 再加一个 8.8.8.8。</td>
											</tr>
											<tr>
												<th>最近日志</th>
												<td><span id="netwatch_log" style="font-size:12px;">-</span></td>
											</tr>
											<tr>
												<th>最近五次 Ping</th>
												<td><span id="netwatch_ping_history" style="font-size:12px;">-</span></td>
											</tr>
										</table>
										<div class="apply_gen">
											<input class="button_gen" onClick="onSubmitCtrl()" type="button" value="提交" />
											<input class="button_gen" onClick="onTestCtrl()" type="button" value="立即检测" />
										</div>
										<div style="margin:30px 0 10px 5px;" class="splitLine"></div>
									</td>
								</tr>
							</table>
						</td>
					</tr>
				</table>
			</td>
			<td width="10" align="center" valign="top"></td>
		</tr>
	</table>
	<div id="footer"></div>
</body>
</html>

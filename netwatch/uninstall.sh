#!/bin/sh
source /koolshare/scripts/base.sh

cd /tmp
cru d netwatch >/dev/null 2>&1

find /koolshare/init.d/ -name "*netwatch.sh*"|xargs rm -rf >/dev/null 2>&1
rm -f /koolshare/res/icon-netwatch.png
rm -f /koolshare/scripts/netwatch*.sh
rm -f /koolshare/scripts/uninstall_netwatch.sh
rm -f /koolshare/webs/Module_netwatch.asp
rm -rf /koolshare/netwatch

values=$(dbus list netwatch_ | cut -d "=" -f 1)
for value in $values
do
	dbus remove $value
done

#!/bin/sh
# Succeeds only if DNS answers on this host. Without that, the VIP is not taken.
exec timeout 3 nslookup -type=a a.root-servers.net "$(cat /tmp/check_target)" >/dev/null 2>&1

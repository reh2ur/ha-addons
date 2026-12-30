#!/bin/sh
# Builds the keepalived config from the add-on options and starts keepalived.
# No custom config file is read, so no scripts can be injected.
set -eu

OPTIONS=/data/options.json
CONFIG=/tmp/keepalived.conf
LAST=/data/last_vip
IP_RE='((25[0-5]|2[0-4][0-9]|1?[0-9]?[0-9])\.){3}(25[0-5]|2[0-4][0-9]|1?[0-9]?[0-9])'

opt() {
    jq -r ".$1 // \"\"" "$OPTIONS"
}

# grep works line by line, so multi-line values must be rejected first.
NL='
'
check() {
    case $2 in *"$NL"*) echo "Invalid option $1: line break" >&2; exit 1 ;; esac
    printf '%s\n' "$2" | grep -Eqx "$3" || {
        echo "Invalid option $1: $2" >&2
        exit 1
    }
}

interface=$(opt interface)
virtual_ip=$(opt virtual_ip)
router_id=$(opt router_id)
priority=$(opt priority)

check interface "$interface" '[A-Za-z0-9_.-]{1,15}'
check virtual_ip "$virtual_ip" "$IP_RE/(3[0-2]|[12]?[0-9])"
check router_id "$router_id" '[0-9]{1,3}'
check priority "$priority" '[0-9]{1,3}'

# A killed keepalived leaves its address behind. Remove it before starting.
if [ -f "$LAST" ]; then
    read -r old_ip old_if < "$LAST" || true
    ip addr del "$old_ip" dev "$old_if" 2>/dev/null || true
fi

# The health check asks the DNS server on this host's own address.
host_ip=$(ip -4 -o addr show dev "$interface" scope global | awk '{print $4}' | cut -d/ -f1 | head -n1)
check "interface address" "$host_ip" "$IP_RE"
echo "$host_ip" > /tmp/check_target
echo "$virtual_ip $interface" > "$LAST"

umask 077
cat > "$CONFIG" <<CONF
global_defs {
    enable_script_security
    script_user root
}
vrrp_script dns_ok {
    script "/check.sh"
    interval 5
    timeout 4
    fall 2
    rise 2
}
vrrp_instance dns {
    state BACKUP
    interface $interface
    virtual_router_id $router_id
    priority $priority
    advert_int 1
    virtual_ipaddress {
        $virtual_ip
    }
    track_script {
        dns_ok
    }
}
CONF

exec keepalived --dont-fork --log-console --vrrp --use-file "$CONFIG"

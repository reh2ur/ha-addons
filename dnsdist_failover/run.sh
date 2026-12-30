#!/bin/sh
# Builds the dnsdist config from the add-on options and starts dnsdist.
set -eu

OPTIONS=/data/options.json
CONFIG=/tmp/dnsdist.conf
IP_RE='((25[0-5]|2[0-4][0-9]|1?[0-9]?[0-9])\.){3}(25[0-5]|2[0-4][0-9]|1?[0-9]?[0-9])'

# grep works line by line, so multi-line values must be rejected first.
NL='
'
# Only plain IPv4 addresses may end up in the Lua config.
check_ip() {
    case $1 in *"$NL"*) echo "Invalid IPv4 address (line break)" >&2; exit 1 ;; esac
    printf '%s\n' "$1" | grep -Eqx "$IP_RE" || {
        echo "Invalid IPv4 address: $1" >&2
        exit 1
    }
}

primary=$(jq -r '.primary // ""' "$OPTIONS")
check_ip "$primary"
local_dns=$(jq -r '.local_dns // ""' "$OPTIONS")
[ -z "$local_dns" ] || check_ip "$local_dns"
# -e makes a missing or empty fallback list an error.
fallback=$(jq -er '.fallback[]' "$OPTIONS") || {
    echo "At least one fallback server is required" >&2
    exit 1
}

CHECK='maxCheckFailures=3, rise=2, mustResolve=true, sockets=16'

{
    echo 'setLocal("0.0.0.0:53")'
    echo 'setRandomizedIdsOverUDP(true)'
    echo 'setRandomizedOutgoingSockets(true)'
    echo 'setServFailWhenNoServer(true)'
    # dnsdist counts up to 10000 queued TCP connections as possible file
    # descriptors and warns against the container limit of 1024. A home needs few.
    echo 'setMaxTCPQueuedConnections(100)'

    echo "newServer({address=\"$primary:53\", name=\"primary\", pool=\"primary\", useClientSubnet=true, $CHECK})"
    for ip in $fallback; do
        check_ip "$ip"
        echo "newServer({address=\"$ip:53\", useClientSubnet=true, $CHECK})"
    done
    [ -z "$local_dns" ] || echo "newServer({address=\"$local_dns:53\", name=\"local\", pool=\"local\", $CHECK})"
    echo 'setServerPolicy(firstAvailable)'

    # Normal case: Pi-hole gets the real client address (EDNS Client Subnet).
    echo 'addAction(PoolAvailableRule("primary"), SetECSOverrideAction(true))'
    echo 'addAction(PoolAvailableRule("primary"), SetECSPrefixLengthAction(32, 128))'
    echo 'addAction(PoolAvailableRule("primary"), PoolAction("primary"))'

    # Failover: local names must not reach public resolvers.
    if [ -n "$local_dns" ]; then
        action='PoolAction("local")'
    else
        action='RCodeAction(DNSRCode.REFUSED)'
    fi
    echo "addAction(QNameSuffixRule({\"fritz.box.\", \"lan.\", \"local.\", \"home.arpa.\", \"internal.\", \"10.in-addr.arpa.\", \"168.192.in-addr.arpa.\"}), $action)"
    echo "addAction(RegexRule([[\\.(1[6-9]|2[0-9]|3[01])\\.172\\.in-addr\\.arpa\$]]), $action)"

    # Failover: overwrite any client supplied subnet with an empty one.
    echo 'addAction(AllRule(), SetECSOverrideAction(true))'
    echo 'addAction(AllRule(), SetECSPrefixLengthAction(0, 0))'
} > "$CONFIG"

dnsdist -C "$CONFIG" --check-config
exec dnsdist -C "$CONFIG" --supervised -u dnsdist -g dnsdist

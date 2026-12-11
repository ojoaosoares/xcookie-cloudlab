#!/bin/bash
set -euo pipefail

ROLE="${1:?client, attacker, edge, or server}"
VIP="10.10.1.100"
STATE=/local/setup-state
LOGDIR=/local/logs

mkdir -p "${STATE}" "${LOGDIR}"
exec >>"${LOGDIR}/setup.log" 2>&1
echo "=== $(date -Is) node-setup ${ROLE} (kernel $(uname -r)) ==="

export DEBIAN_FRONTEND=noninteractive
APT="apt-get -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold"

done_() { touch "${STATE}/$1"; echo "--- stage $1 done"; }
has() { [ -e "${STATE}/$1" ]; }

if ! has kernel; then
    if [ "$(uname -r | cut -d. -f1)" -lt 7 ]; then
        ${APT} update
        ${APT} install linux-generic-hwe-24.04
        touch "${STATE}/kernel-installed"
        sync
        reboot
        exit 0
    fi
    done_ kernel
fi

if ! has packages; then
    ${APT} update
    ${APT} install build-essential git clang llvm libelf-dev zlib1g-dev \
        libbpf-dev libxdp-dev libssl-dev pkg-config dwarves \
        "linux-headers-$(uname -r)" "linux-tools-$(uname -r)" linux-tools-common \
        ethtool iproute2 tmux curl jq hping3 nginx python3
    done_ packages
fi

if [ "${ROLE}" = "server" ] && ! has pahole; then
    # Ubuntu 24.04 ships pahole 1.25; module BTF for kernel 7.x needs >= 1.27.
    ${APT} install cmake libdw-dev
    rm -rf /tmp/dwarves
    git clone --depth 1 --branch v1.30 https://git.kernel.org/pub/scm/devel/pahole/pahole.git /tmp/dwarves
    git -C /tmp/dwarves submodule update --init --depth 1
    mkdir -p /tmp/dwarves/build
    (cd /tmp/dwarves/build && cmake -DCMAKE_INSTALL_PREFIX=/usr/local -D__LIB=lib .. && \
        make -j"$(nproc)" && make install)
    echo /usr/local/lib > /etc/ld.so.conf.d/local.conf
    ldconfig
    done_ pahole
fi

if [ "${ROLE}" = "client" ] && ! has wrk; then
    git clone --depth 1 https://github.com/wg/wrk.git /tmp/wrk && \
        make -C /tmp/wrk -j"$(nproc)" && cp /tmp/wrk/wrk /usr/local/bin/wrk
    done_ wrk
fi

# Runtime state (not persisted across reboot): reapply on every boot.
if [ "${ROLE}" = "server" ]; then
    sysctl -w net.ipv4.conf.all.arp_ignore=1
    sysctl -w net.ipv4.conf.all.arp_announce=2
    sysctl -w net.ipv4.tcp_syncookies=1
    ip addr add "${VIP}/32" dev lo 2>/dev/null || true
    systemctl enable --now nginx || true
    bash /local/repository/setup/clone-xcookie.sh || true
    # kmod for reqsk --reuse-tw; needs pahole + the xCookie tree (skipped if absent).
    bash /local/repository/setup/server-kmod.sh || echo "server-kmod failed (non-fatal)"
fi

if [ "${ROLE}" = "edge" ]; then
    bash /local/repository/setup/clone-xcookie.sh || true
fi

# The edge never answers ARP for the VIP: pin it on the traffic generators.
if [ "${ROLE}" = "client" ] || [ "${ROLE}" = "attacker" ]; then
    nohup bash /local/repository/setup/arp-vip.sh >>"${LOGDIR}/arp-vip.log" 2>&1 &
fi

done_ done
echo "=== $(date -Is) node-setup ${ROLE} finished ==="

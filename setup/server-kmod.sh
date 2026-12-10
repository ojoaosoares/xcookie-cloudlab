#!/bin/bash
# Build (with module BTF) and load kmod/xcookie_tw.ko on the server.
# Needs the xCookie tree: $XCOOKIE_DIR, /local/xCookie or ~/xCookie.
set -euo pipefail
for d in "${XCOOKIE_DIR:-}" /local/xCookie /users/*/xCookie; do
    [ -n "${d}" ] && [ -x "${d}/kmod/build.sh" ] && DIR="${d}" && break
done
[ -n "${DIR:-}" ] || { echo "server-kmod: no xCookie tree found, skipping"; exit 0; }
lsmod | grep -q '^xcookie_tw' && { echo "xcookie_tw already loaded"; exit 0; }
KO="${DIR}/kmod/xcookie_tw.ko"
STAMP="${DIR}/kmod/.built-for"
if [ ! -e "${KO}" ] || [ "$(cat "${STAMP}" 2>/dev/null)" != "$(uname -r)" ]; then
    OWNER=$(stat -c %U "${DIR}")
    sudo -u "${OWNER}" env PATH="/usr/local/bin:${PATH}" "${DIR}/kmod/build.sh"
    uname -r > "${STAMP}"; chown "${OWNER}" "${STAMP}"
fi
insmod "${KO}"
echo "xcookie_tw loaded"

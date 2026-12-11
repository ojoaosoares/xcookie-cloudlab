#!/bin/bash
# Run on your workstation. Clones/updates the private xCookie repo on the nodes
# through your forwarded SSH agent (ssh -A): no key is ever copied to CloudLab.
# Usage: sync-xcookie.sh <user@host> [<user@host> ...]
set -euo pipefail
ssh-add -l >/dev/null 2>&1 || { echo "no ssh-agent with keys (run ssh-add)"; exit 1; }
for h in "$@"; do
    echo "== ${h}"
    ssh -A -o StrictHostKeyChecking=accept-new "${h}" '
        set -e
        ssh-keyscan -t ed25519 github.com 2>/dev/null | sudo tee -a /etc/ssh/ssh_known_hosts >/dev/null
        D=/local/xCookie
        if [ -d $D/.git ]; then git -C $D pull -q --ff-only; else sudo install -d -o "$USER" $D && git clone -q git@github.com:ojoaosoares/xCookie.git $D; fi
        make -C $D -j"$(nproc)" >/dev/null
        sudo bash /local/repository/setup/server-kmod.sh || true
        echo "xCookie ready at $D"'
done

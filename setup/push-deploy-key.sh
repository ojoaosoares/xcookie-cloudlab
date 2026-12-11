#!/bin/bash
# Run on your workstation: copy the deploy key to the nodes and (re)run setup.
# Usage: push-deploy-key.sh <host> [<host> ...]   (default key ~/.ssh/xcookie_deploy)
set -euo pipefail
KEY="${KEY:-$HOME/.ssh/xcookie_deploy}"
for h in "$@"; do
    scp -q "${KEY}" "${h}:/tmp/xcookie_deploy_key"
    ssh "${h}" "sudo install -m 600 /tmp/xcookie_deploy_key /local/xcookie_deploy_key && rm /tmp/xcookie_deploy_key && sudo bash /local/repository/setup/clone-xcookie.sh"
done

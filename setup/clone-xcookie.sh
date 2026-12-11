#!/bin/bash
# Clone/update the private xCookie repo into /local/xCookie using a read-only
# GitHub deploy key at /local/xcookie_deploy_key (copy it with
# setup/push-deploy-key.sh from your workstation). Skips quietly without a key.
set -uo pipefail
KEY=/local/xcookie_deploy_key
DIR=/local/xCookie
REPO=git@github.com:ojoaosoares/xCookie.git
[ -s "${KEY}" ] || { echo "clone-xcookie: no ${KEY}, skipping"; exit 0; }
chmod 600 "${KEY}"
export GIT_SSH_COMMAND="ssh -i ${KEY} -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o BatchMode=yes"
if [ -d "${DIR}/.git" ]; then
    git -C "${DIR}" pull -q --ff-only || echo "clone-xcookie: pull failed"
else
    git clone -q "${REPO}" "${DIR}" || { echo "clone-xcookie: clone failed"; exit 0; }
fi
mkdir -p "${DIR}/obj" "${DIR}/bin"
make -C "${DIR}" -j"$(nproc)" >/dev/null 2>&1 || echo "clone-xcookie: make failed"
echo "clone-xcookie: ready at ${DIR}"

#!/bin/bash
# Install + enroll a Wazuh agent on a Debian/Ubuntu host (for the internet-facing
# cloud VPSes reporting to the Tower01 manager via the WAN port-forward).
# Root shell:   curl -s <raw-url> | WAZUH_MANAGER=<ip> WAZUH_AGENT_NAME=<name> bash
# Sudo user:    curl -s <raw-url> | sudo WAZUH_MANAGER=<ip> WAZUH_AGENT_NAME=<name> bash
set -euo pipefail
: "${WAZUH_MANAGER:?set WAZUH_MANAGER=<manager ip>}"
: "${WAZUH_AGENT_NAME:=$(hostname)}"
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y gnupg apt-transport-https curl
curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH \
  | gpg --no-default-keyring --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import
chmod 644 /usr/share/keyrings/wazuh.gpg
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" \
  > /etc/apt/sources.list.d/wazuh.list
apt-get update
WAZUH_MANAGER="$WAZUH_MANAGER" WAZUH_AGENT_NAME="$WAZUH_AGENT_NAME" apt-get install -y wazuh-agent

systemctl daemon-reload
systemctl enable wazuh-agent
systemctl start wazuh-agent
sleep 5
echo "--- wazuh-agent status: $(systemctl is-active wazuh-agent) (name=$WAZUH_AGENT_NAME manager=$WAZUH_MANAGER)"
grep -iE "Connected to the server|Requesting a key|Valid key|Unable|ERROR" /var/ossec/logs/ossec.log 2>/dev/null | tail -n 6 || true

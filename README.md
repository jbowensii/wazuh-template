# Wazuh SIEM — Unraid Single-Node Deployment

Open-source SIEM + XDR stack (manager, indexer, dashboard) deployed via Docker Compose on Unraid.

Based on the official [wazuh/wazuh-docker](https://github.com/wazuh/wazuh-docker) v4.14.11 single-node deployment, with all credentials externalized to `.env`.

## Requirements

- Unraid with [Docker Compose Manager](https://forums.unraid.net/topic/114415-plugin-docker-compose-manager/) plugin
- Minimum 4 CPU cores, 8 GB RAM, 50 GB disk on the target tower
- `vm.max_map_count=262144` on the Docker host (setup.sh handles this)

## Quick Start

1. **Clone this repo** to your Unraid server's appdata:

   ```bash
   cd /mnt/user/appdata
   git clone https://github.com/jbowensii/wazuh-template.git wazuh
   cd wazuh
   ```

2. **Configure credentials:**

   ```bash
   cp .env.example .env
   # Edit .env — set real passwords for INDEXER_PASSWORD, DASHBOARD_PASSWORD, API_PASSWORD
   ```

3. **Run first-time setup** (generates certs, sets kernel params, patches configs):

   ```bash
   bash setup.sh
   ```

4. **Start the stack** via Compose Manager or CLI:

   ```bash
   docker compose up -d
   ```

5. **Access the dashboard** at `https://<tower-ip>:443`
   - Login: `admin` / your `INDEXER_PASSWORD`

## Installing Wazuh Agents

After the stack is running, install lightweight agents on each tower:

```bash
# On each Unraid tower (via ttyd terminal):
curl -so wazuh-agent-4.14.11-1.x86_64.rpm https://packages.wazuh.com/4.x/yum/wazuh-agent-4.14.11-1.x86_64.rpm
WAZUH_MANAGER="<tower01-ip>" rpm -ihv wazuh-agent-4.14.11-1.x86_64.rpm
systemctl enable wazuh-agent && systemctl start wazuh-agent
```

## File Structure

```
.env.example          # Template — copy to .env, fill in passwords
.env                  # YOUR credentials (git-ignored)
docker-compose.yml    # 3-service stack, parameterized from .env
generate-certs.yml    # One-shot cert generator
setup.sh              # First-run script
config/
  certs.yml           # Node definitions for cert generation
  wazuh_indexer_ssl_certs/  # Generated certs (git-ignored)
  wazuh_indexer/
    wazuh.indexer.yml       # OpenSearch config
    internal_users.yml      # User hashes
  wazuh_dashboard/
    opensearch_dashboards.yml
    wazuh.yml               # Dashboard → manager API connection
  wazuh_cluster/
    wazuh_manager.conf      # Manager ossec.conf
```

## Updating

```bash
# Edit .env — bump WAZUH_VERSION to the new release
docker compose pull
docker compose up -d
```

## License

Wazuh is licensed under GPLv2. This template repo is MIT.

#!/bin/bash
# Rotate Wazuh internal service-account passwords to strong random values.
# Targets: kibanaserver (dashboard -> indexer) and wazuh-wui (dashboard -> manager API).
# Values are generated on-box, wired consistently into .env, internal_users.yml and
# wazuh.yml, and NEVER printed. The admin login is untouched.
# Usage (on the Wazuh host):  bash rotate-service-accounts.sh
set -euo pipefail
DIR=/mnt/user/appdata/wazuh
cd "$DIR"

SYM='!@#%^*-_+=.,'
gen() {                     # 27 chars, guaranteed lower/upper/digit/symbol, .env/YAML-safe
  local core s
  core=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24)
  s="${SYM:$((RANDOM % ${#SYM})):1}"
  printf '%s' "aZ9${s}${core}"
}
K=$(gen)   # kibanaserver
A=$(gen)   # wazuh-wui API

echo "[1/6] writing new passwords into .env"
python3 - "$K" "$A" <<'PY'
import sys, re
k, a = sys.argv[1], sys.argv[2]
p = '.env'; t = open(p).read()
t = re.sub(r'^DASHBOARD_PASSWORD=.*$', lambda m: 'DASHBOARD_PASSWORD=' + k, t, flags=re.M)
t = re.sub(r'^API_PASSWORD=.*$',      lambda m: 'API_PASSWORD=' + a,      t, flags=re.M)
open(p, 'w').write(t)
PY

echo "[2/6] docker compose down"
docker compose down

echo "[3/6] generating kibanaserver bcrypt hash"
H=$(docker run --rm wazuh/wazuh-indexer:4.14.11 \
      bash /usr/share/wazuh-indexer/plugins/opensearch-security/tools/hash.sh -p "$K" 2>/dev/null \
    | grep -E '^\$2[aby]\$' | tail -1)
[ -n "$H" ] || { echo "FAIL: no hash produced"; exit 1; }

echo "[4/6] writing hash + API password into config files"
python3 - "$H" "$A" <<'PY'
import sys, re
h, a = sys.argv[1], sys.argv[2]
# kibanaserver hash, only inside its block
p = 'config/wazuh_indexer/internal_users.yml'
lines = open(p).read().splitlines(); out = []; inblk = False
for ln in lines:
    if re.match(r'^kibanaserver:\s*$', ln):
        inblk = True
    elif re.match(r'^\S', ln):
        inblk = False
    if inblk and re.match(r'^\s*hash:', ln):
        ln = re.sub(r'(^\s*hash:\s*).*$', lambda m: m.group(1) + '"' + h + '"', ln)
    out.append(ln)
open(p, 'w').write('\n'.join(out) + '\n')
# wazuh-wui API password
p2 = 'config/wazuh_dashboard/wazuh.yml'; t = open(p2).read()
t = re.sub(r'(password:\s*).*', lambda m: m.group(1) + '"' + a + '"', t)
open(p2, 'w').write(t)
PY

echo "[5/6] docker compose up -d"
docker compose up -d

echo "[6/6] waiting for indexer, then applying security config"
for i in $(seq 1 30); do
  c=$(curl -sk -o /dev/null -w '%{http_code}' https://localhost:9200 2>/dev/null || true)
  [ "$c" = "401" ] && break        # up with security active
  sleep 10
done
docker exec wazuh-wazuh.indexer-1 bash -c 'export JAVA_HOME=/usr/share/wazuh-indexer/jdk; D=/usr/share/wazuh-indexer; bash $D/plugins/opensearch-security/tools/securityadmin.sh -cd $D/config/opensearch-security/ -nhnv -cacert $D/config/certs/root-ca.pem -cert $D/config/certs/admin.pem -key $D/config/certs/admin-key.pem -p 9200 -icl' | tail -6

echo "ROTATION COMPLETE - kibanaserver + wazuh-wui set to random values (none printed); admin untouched."

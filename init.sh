#!/bin/bash
set -eo pipefail
#### existing vars
# RAM_GB
# PORT
# RCON_PORT
# ADMIN_PASSWORD
# SERVER_PASSWORD
# SERVER_NAME
# SERVER_PUBLIC: true/false
# RCON_PASSWORD

#pretty output
b()   { printf '\033[1m%s\033[0m' "$*"; }
say()  { printf '\033[1;32m>>>\033[0m %s\n' "$*"; }
step() { printf '\n\033[1;36m== %s ==\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!!!\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mXXX %s\033[0m\n' "$*" >&2; exit 1; }
ask()  { local p="$1" d="${2:-}" a; read -rp "$(printf '\033[1;36m?\033[0m') $p ${d:+[$d] }" a; printf '%s' "${a:-$d}"; }

#env variables
DEF_RAM="8"
DEF_PORT="16261"
DEF_RCON_PORT="27015"
SERVERNAME="${SERVER_NAME:-My Project Zomboid Server}"
WS="$INSTALL_DIR/steamapps/workshop/content/108600"

#env check

##admin password check
bad_pw() { case "$1" in *' '*|*'"'*|*"'"*|*'\'*) return 0 ;; *) return 1 ;; esac; }
if [ -z "$ADMIN_PASSWORD" ] || bad_pw "$ADMIN_PASSWORD"; then
  echo "ERROR: ADMIN_PASSWORD is not set or contains invalid characters (spaces, quotes, backslashes)."
  exit 1
fi

##resource check
[[ "$RAM_GB" =~ ^[0-9]+$ ]] && [ "$RAM_GB" -ge 2 ] || { warn "'$RAM_GB' isn't a valid GB amount; using ${DEF_RAM}G."; RAM_GB=$DEF_RAM; }
DETECT_GB=$(awk '/MemTotal/{printf "%d", $2/1024/1024}' /proc/meminfo)
AVAIL_DISK_GB=$(df -BG --output=avail "$(dirname "$INSTALL_DIR")" 2>/dev/null | tail -1 | tr -dc '0-9')
[ "${DETECT_GB:-0}" -lt 6 ] && warn "Only ${DETECT_GB}G RAM. 8G+ is recommended; below 6G expect trouble (JVM + box64 overhead)."
[ "${AVAIL_DISK_GB:-99}" -lt 12 ] && warn "Only ${AVAIL_DISK_GB}G free disk. The server alone is ~7G; 12G+ free is recommended."

##port check
[[ "$PORT" =~ ^[0-9]+$ ]] && [ "$PORT" -ge 1024 ] && [ "$PORT" -le 65534 ] || { warn "'$PORT' isn't a valid port; using ${DEF_PORT}."; PORT=$DEF_PORT; }
if [ -v RCON_PORT ]; then
    [[ "$RCON_PORT" =~ ^[0-9]+$ ]] && [ "$RCON_PORT" -ge 1024 ] && [ "$RCON_PORT" -le 65534 ] || { warn "'$RCON_PORT' isn't a valid port; using ${DEF_RCON_PORT}."; RCON_PORT=$DEF_RCON_PORT; }
else
    RCON_PORT=$DEF_RCON_PORT
fi

##public/private check
if [ -v SERVER_PUBLIC ]; then
    case "$SERVER_PUBLIC" in
        true|false) ;;
        *) warn "'$SERVER_PUBLIC' isn't a valid value for SERVER_PUBLIC; using default (private)."; SERVER_PUBLIC="false" ;;
    esac
else
    say "No public/private status set; defaulting to private."
    SERVER_PUBLIC="false"
fi

#game branch
if [ -n "${SERVER_BRANCH-}" ]; then
  BRANCH="$SERVER_BRANCH"
else
  say "No branch specified; using default."
  BRANCH="public"
fi
say "Branch: $(b "$BRANCH")"

#download and install the server
step "Downloading Project Zomboid B42 server (branch: $BRANCH) — this can take several minutes"
cd "$INSTALL_DIR" && "$DD_DIR/DepotDownloader" -app 380870 -dir "$INSTALL_DIR" -branch "$BRANCH" -os linux || die "DepotDownloader failed to download the server. Check your network connection and try again."
chmod +x "$INSTALL_DIR/ProjectZomboid64" "$INSTALL_DIR"/*.sh
chmod +x "$INSTALL_DIR"/jre64/bin/* 2>/dev/null
[ -e "$INSTALL_DIR/jre64/lib/jspawnhelper" ] && chmod +x "$INSTALL_DIR/jre64/lib/jspawnhelper"

#configure the server
step "Configuring the server"
##set the RAM in the server config template
sed "s/__XMX__/${RAM_GB}g/" "/server/templates/ProjectZomboid64.json" > "$INSTALL_DIR/ProjectZomboid64.json"
##create the server config file if it doesn't exist
SERVERINI="${CACHEDIR}/Server/${SERVERNAME}.ini"
if [ ! -f "${SERVERINI}" ]; then
  mkdir -p "${CACHEDIR}/Server/"
  touch "${SERVERINI}"
fi
## add a function to set or update a key-value pair in the ini file
escape_sed_replacement() {
  printf '%s' "$1" | sed 's/[&|\\]/\\&/g'
}

set_ini_option() {
  local key="$1"
  local value="$2"

  if grep -q "^${key}=" "${SERVERINI}"; then
    value=$(escape_sed_replacement "$value")
    sed -i "s|^${key}=.*|${key}=${value}|" "${SERVERINI}"
  else
    printf '%s=%s\n' "$key" "$value" >> "${SERVERINI}"
  fi
}
##write the server config
if [ -n "$SERVER_PASSWORD" ]; then
  say "Setting server password."
  set_ini_option Password "$SERVER_PASSWORD"
elif [ -v SERVER_PASSWORD ]; then
  say "Setting server password to empty string."
  set_ini_option Password ""
else
  say "No server password supplied, keeping existing value."
fi

if [ -n "$RCON_PASSWORD" ]; then
  say "Setting RCON password."
  set_ini_option RCONPassword "$RCON_PASSWORD"
elif [ -v RCON_PASSWORD ]; then
  say "Setting RCON password to empty string."
  set_ini_option RCONPassword ""
else
  say "No RCON password supplied, keeping existing value."
fi

say "Setting RCON port."
set_ini_option RCONPort "$RCON_PORT"

say "Setting server public/private status."
set_ini_option Public "$SERVER_PUBLIC"

say "Creating wrapper script for starting the server."
mkdir -p "$INSTALL_DIR/java_arm64"
cat <<'EOF' > "$INSTALL_DIR/java_arm64/java"
#!/bin/bash
set -eo pipefail
box64 "${INSTALL_DIR}/jre64/bin/java" "$@"
EOF

chmod +x "$INSTALL_DIR/java_arm64/java"

step "Booting the server."
export PATH="${INSTALL_DIR}/java_arm64:$PATH"
export LD_LIBRARY_PATH="${INSTALL_DIR}/linux64:${INSTALL_DIR}/natives:${INSTALL_DIR}:${INSTALL_DIR}/jre64/lib:${LD_LIBRARY_PATH}"
JSIG="libjsig.so"
LD_PRELOAD="${LD_PRELOAD}:${JSIG}" exec box64 "$INSTALL_DIR/ProjectZomboid64" -adminpassword "$ADMIN_PASSWORD" -servername "$SERVERNAME" -port "$PORT" -udpport "$((PORT + 1))" -cachedir="$CACHEDIR" "$@"

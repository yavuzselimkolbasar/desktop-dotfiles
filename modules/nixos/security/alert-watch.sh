# dots-alert-watch UNIT...
# Follows the journal of the given units and turns Falco alerts and ClamAV
# detections into dots-alert notifications. When a trap fires (a Falco rule
# tagged "pause": ransomware decoys, credential honeypots), the process that
# touched it is paused (SIGSTOP) before anything else.

declare -A last_sent
cooldown=1800 # same alert at most every 30 minutes

# Returns 0 (true) if this alert was already sent recently.
throttled() {
  local key=$1 now
  now=$(date +%s)
  if [ -n "${last_sent[$key]:-}" ] && [ $((now - last_sent[$key])) -lt "$cooldown" ]; then
    return 0
  fi
  last_sent[$key]=$now
  return 1
}

# Only programs of the desktop user are paused. System services (the
# antivirus moving a file to quarantine, a root restore) are reported instead.
user_uid=$(id -u "$USER_NAME")
owned_by_user() {
  local uid
  uid=$(awk '/^Uid:/ { print $2 }' "/proc/$1/status" 2>/dev/null) || return 1
  [ "$uid" = "$user_uid" ]
}

# Pauses a process and everything it started, so a helper can't resume it.
pause_tree() {
  local pid=$1 child
  kill -STOP "$pid" 2>/dev/null || return 1
  for child in $(pgrep --parent "$pid" 2>/dev/null); do
    pause_tree "$child" || true
  done
}

handle_falco() {
  local msg=$1 rule priority output pid name
  [[ $msg == '{'* ]] || return 0 # startup and log lines, not alerts
  rule=$(jq -r '.rule // empty' <<<"$msg" 2>/dev/null) || return 0
  [ -n "$rule" ] || return 0
  priority=$(jq -r '.priority // "Warning"' <<<"$msg")
  output=$(jq -r '.output // ""' <<<"$msg")

  if [ "$(jq -r '(.tags // []) | index("pause") != null' <<<"$msg")" = true ]; then
    pid=$(jq -r '.output_fields["proc.pid"] // empty' <<<"$msg")
    name=$(jq -r '.output_fields["proc.name"] // "unknown"' <<<"$msg")
    if [[ $pid =~ ^[0-9]+$ ]] && [ "$pid" -gt 1 ] && owned_by_user "$pid" && pause_tree "$pid"; then
      dots-alert critical "$rule: program paused" \
        "'$name' (PID $pid) and the programs it started were paused. If you trust it: sudo pkill -CONT --parent $pid; sudo kill -CONT $pid. Otherwise: sudo kill -KILL $pid"
    elif ! throttled "trap:$rule"; then
      dots-alert critical "$rule" "$output"
    fi
    return 0
  fi

  throttled "falco:$rule" && return 0
  case $priority in
    Emergency | Alert | Critical | Error) dots-alert critical "Suspicious activity: $rule" "$output" ;;
    *) dots-alert normal "Suspicious activity: $rule" "$output" ;;
  esac
}

handle_clamav() {
  local unit=$1 msg=$2
  [[ $msg == *" FOUND"* ]] || return 0
  throttled "clamav:$msg" && return 0
  if [ "$unit" = clamav-clamonacc.service ]; then
    dots-alert critical "Malware blocked" "$msg. The file was moved to quarantine (see: dots security)."
  else
    dots-alert critical "Malware found by the weekly scan" "$msg. Delete it, or check it at virustotal.com."
  fi
}

args=()
for unit in "$@"; do args+=(--unit="$unit"); done

journalctl --follow --lines=0 --output=json "${args[@]}" | while IFS= read -r entry; do
  unit=$(jq -r '._SYSTEMD_UNIT // ""' <<<"$entry" 2>/dev/null) || continue
  msg=$(jq -r 'if (.MESSAGE | type) == "string" then .MESSAGE else "" end' <<<"$entry" 2>/dev/null) || continue
  case $unit in
    falco.service) handle_falco "$msg" ;;
    clamav-*.service | clamdscan.service) handle_clamav "$unit" "$msg" ;;
  esac
done

#!/usr/bin/env bash
# Create a shareable pseudonymized copy of a JSONL transcript.
# macOS Bash 3.2+; no Python or other language runtime required.

set -euo pipefail

SOURCE=""
DEST=""
DRY_RUN=0
FORCE=0
EMAIL_MAP=""; HOST_MAP=""; IP_MAP=""; USER_MAP=""; SECRET_MAP=""
EMAIL_NEXT=0; HOST_NEXT=0; IP_NEXT=0; USER_NEXT=0; SECRET_NEXT=0
REPLACED_EMAIL=0; REPLACED_HOST=0; REPLACED_IP=0; REPLACED_USER=0; REPLACED_SECRET=0; REPLACED_SECRET_FIELD=0

usage() {
  cat <<'EOF'
Usage: bash anonymize_session_transcript.sh SOURCE [options]
  -o, --output PATH  Output path (default: SOURCE with .anonymized.jsonl suffix)
      --dry-run      Report transformations without writing a file
      --force        Replace an existing output file
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    -o|--output) DEST="${2:-}"; shift ;;
    --output=*) DEST="${1#*=}" ;;
    --dry-run) DRY_RUN=1 ;;
    --force) FORCE=1 ;;
    -*) printf 'ERROR: Unknown option: %s\n' "$1" >&2; exit 2 ;;
    *) [[ -z "$SOURCE" ]] || { printf 'ERROR: Only one source is allowed\n' >&2; exit 2; }; SOURCE="$1" ;;
  esac
  shift
done
[[ -n "$SOURCE" && -f "$SOURCE" ]] || { printf 'ERROR: SOURCE must be a readable file\n' >&2; exit 2; }
if [[ -z "$DEST" ]]; then
  if [[ "$SOURCE" == *.jsonl ]]; then DEST="${SOURCE%.jsonl}.anonymized.jsonl"; else DEST="$SOURCE.anonymized.jsonl"; fi
fi
[[ "$DRY_RUN" -eq 1 || ! -e "$DEST" || "$FORCE" -eq 1 ]] || { printf 'ERROR: Output exists: %s (use --force to replace it)\n' "$DEST" >&2; exit 2; }

# Bash 3.2 lacks associative arrays. These newline/tab maps safely cover the
# identifier patterns below, which cannot contain either delimiter.
alias_for() {
  local category="$1" value="$2" map="" next=0 prefix="" known alias
  case "$category" in
    email) map="$EMAIL_MAP"; next="$EMAIL_NEXT"; prefix=EMAIL ;;
    host) map="$HOST_MAP"; next="$HOST_NEXT"; prefix=HOST ;;
    ip) map="$IP_MAP"; next="$IP_NEXT"; prefix=IP ;;
    user) map="$USER_MAP"; next="$USER_NEXT"; prefix=USER ;;
    secret) map="$SECRET_MAP"; next="$SECRET_NEXT"; prefix=SECRET ;;
  esac
  while IFS=$'\t' read -r known alias; do
    [[ "$known" == "$value" ]] && { REPLACEMENT="$alias"; return; }
  done <<< "$map"
  next=$((next + 1))
  REPLACEMENT="<$prefix""_$next>"
  map="${map}${map:+$'\n'}${value}"$'\t'"${REPLACEMENT}"
  case "$category" in
    email) EMAIL_MAP="$map"; EMAIL_NEXT="$next" ;;
    host) HOST_MAP="$map"; HOST_NEXT="$next" ;;
    ip) IP_MAP="$map"; IP_NEXT="$next" ;;
    user) USER_MAP="$map"; USER_NEXT="$next" ;;
    secret) SECRET_MAP="$map"; SECRET_NEXT="$next" ;;
  esac
}

count() {
  case "$1" in
    email) REPLACED_EMAIL=$((REPLACED_EMAIL + 1)) ;;
    host) REPLACED_HOST=$((REPLACED_HOST + 1)) ;;
    ip) REPLACED_IP=$((REPLACED_IP + 1)) ;;
    user) REPLACED_USER=$((REPLACED_USER + 1)) ;;
    secret) REPLACED_SECRET=$((REPLACED_SECRET + 1)) ;;
  esac
}

replace_matches() {
  local category="$1" regex="$2" text="$3" match before after
  while [[ "$text" =~ $regex ]]; do
    match="${BASH_REMATCH[0]}"
    before="${text%%"$match"*}"; after="${text#*"$match"}"
    alias_for "$category" "$match"; count "$category"
    text="$before$REPLACEMENT$after"
  done
  TRANSFORMED="$text"
}

redact_secret_fields() {
  local text="$1" remaining="$1" result="" match key before after
  local regex='"(api[_-]?key|authorization|cookie|password|secret|credential|private[_-]?key|access[_-]?key|auth[_-]?token|refresh[_-]?token|id[_-]?token|token)"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"'
  while [[ "$remaining" =~ $regex ]]; do
    match="${BASH_REMATCH[0]}"; key="${BASH_REMATCH[1]}"
    before="${remaining%%"$match"*}"; after="${remaining#*"$match"}"
    result="$result$before\"$key\":\"<REDACTED_SECRET>\""
    remaining="$after"
    REPLACED_SECRET_FIELD=$((REPLACED_SECRET_FIELD + 1))
  done
  TRANSFORMED="$result$remaining"
}

replace_urls() {
  local text="$1" remaining="$1" result="" url scheme authority hostport hostname port path before after
  local regex='https?://[^[:space:]"<>]+'
  while [[ "$remaining" =~ $regex ]]; do
    url="${BASH_REMATCH[0]}"; scheme="${url%%://*}"; authority="${url#*://}"
    hostport="${authority%%/*}"; path="${authority#"$hostport"}"
    hostname="${hostport%%:*}"; port="${hostport#"$hostname"}"
    [[ -n "$hostname" ]] || break
    alias_for host "$hostname"; count host
    before="${remaining%%"$url"*}"; after="${remaining#*"$url"}"
    result="$result$before$scheme://$REPLACEMENT$port$path"
    remaining="$after"
  done
  TRANSFORMED="$result$remaining"
}

transform_line() {
  local text="$1"
  redact_secret_fields "$text"; text="$TRANSFORMED"
  replace_urls "$text"; text="$TRANSFORMED"
  replace_matches secret '(sk-[A-Za-z0-9_-]{12,}|gh[pousr]_[A-Za-z0-9_]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|Bearer[[:space:]]+[A-Za-z0-9._~-]{12,})' "$text"; text="$TRANSFORMED"
  replace_matches email '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' "$text"; text="$TRANSFORMED"
  replace_matches ip '([0-9]{1,3}\.){3}[0-9]{1,3}' "$text"; text="$TRANSFORMED"
  replace_matches user '/Users/[^/[:space:]:'\''"]+' "$text"; text="$TRANSFORMED"
  replace_matches user '/home/[^/[:space:]:'\''"]+' "$text"; text="$TRANSFORMED"
  printf '%s\n' "$text"
}

LINES=0
if [[ "$DRY_RUN" -eq 0 ]]; then
  mkdir -p "$(dirname "$DEST")"
  TMP_DEST="$(mktemp "$DEST.tmp.XXXXXX")"
  trap 'rm -f "$TMP_DEST"' EXIT
fi
while IFS= read -r line || [[ -n "$line" ]]; do
  LINES=$((LINES + 1))
  if [[ "$DRY_RUN" -eq 0 ]]; then transform_line "$line" >>"$TMP_DEST"; else transform_line "$line" >/dev/null; fi
done < "$SOURCE"

printf 'SOURCE=%s\n' "$(cd "$(dirname "$SOURCE")" && pwd -P)/$(basename "$SOURCE")"
printf 'LINES=%s\nMALFORMED_LINES=0\n' "$LINES"
printf 'REPLACED_EMAIL=%s\nREPLACED_HOST=%s\nREPLACED_IP=%s\nREPLACED_SECRET=%s\nREPLACED_SECRET_FIELD=%s\nREPLACED_USER=%s\n' "$REPLACED_EMAIL" "$REPLACED_HOST" "$REPLACED_IP" "$REPLACED_SECRET" "$REPLACED_SECRET_FIELD" "$REPLACED_USER"
if [[ "$DRY_RUN" -eq 1 ]]; then
  printf 'DRY_RUN=1\n'
else
  mv "$TMP_DEST" "$DEST"; trap - EXIT
  printf 'DEST=%s\n' "$(cd "$(dirname "$DEST")" && pwd -P)/$(basename "$DEST")"
fi

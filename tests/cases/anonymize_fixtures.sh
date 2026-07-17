#!/usr/bin/env bash

run_anonymize_fixture_tests() {
  local source dest out
  source="$TMP/anonymize-source.jsonl"
  dest="$TMP/anonymize-dest.jsonl"
  cat >"$source" <<'EOF'
{"email":"alex@example.com","token":"very-secret-value","message":"alex@example.com used https://internal.example.test:8443/a from /Users/alex/work at 10.0.0.7"}
{"message":"Contact alex@example.com again at https://internal.example.test/status"}
EOF

  out="$(bash "$ROOT/session-transcript/bin/anonymize_session_transcript.sh" "$source" --dry-run)"
  echo "$out" | grep -q '^DRY_RUN=1$' || err "anonymize dry run: missing DRY_RUN"
  [[ ! -e "$source.anonymized.jsonl" ]] || err "anonymize dry run: should not create output"
  pass "anonymize dry run reports without writing"

  bash "$ROOT/session-transcript/bin/anonymize_session_transcript.sh" "$source" --output "$dest" >/dev/null
  grep -q '<EMAIL_1>' "$dest" || err "anonymize: email was not aliased"
  grep -q '<HOST_1>' "$dest" || err "anonymize: host was not aliased"
  grep -q '<USER_1>' "$dest" || err "anonymize: home user was not aliased"
  grep -q '<IP_1>' "$dest" || err "anonymize: IP was not aliased"
  grep -q '<REDACTED_SECRET>' "$dest" || err "anonymize: secret field was not redacted"
  grep -q 'alex@example.com' "$dest" && err "anonymize: raw email remains"
  grep -q 'internal.example.test' "$dest" && err "anonymize: raw host remains"
  grep -q 'very-secret-value' "$dest" && err "anonymize: raw secret remains"
  pass "anonymize replaces direct identifiers consistently"
}

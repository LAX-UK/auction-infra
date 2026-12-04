#!/usr/bin/env bash
# Tests for scripts/db-access using fake doctl, curl and gh programs.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/db-access"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/bin"

TEST_ID=450dec24-6876-497d-84fc-03448317ab8a
TEST_KV=4e9b6eb7-25fc-4e29-9ebb-ad343b161918
PROD_ID=1073b09f-a463-4638-9d36-9bb81c88b6a8
APP=d8f9fadc-e218-4ab7-a30b-021ce9a36930
PROD_APP=75d5c372-a4a6-4e06-ace7-e26a0743d8f6

# Fake doctl: firewall rules live in $FAKE_DIR/<cluster-id>.json.
cat >"$WORK/bin/doctl" <<'FAKE'
#!/usr/bin/env bash
set -euo pipefail
[ "$1 $2" = "databases firewalls" ] || { echo "unexpected doctl call: $*" >&2; exit 9; }
action="$3"; id="$4"; file="$FAKE_DIR/$id.json"
[ -f "$file" ] || echo '[]' >"$file"
echo "$*" >>"$FAKE_DIR/calls.log"
case "$action" in
  list) cat "$file" ;;
  append)
    rule="$6"; type="${rule%%:*}"; value="${rule#*:}"
    jq --arg t "$type" --arg v "$value" --arg u "u-$RANDOM$RANDOM" \
      '. + [{uuid: $u, type: $t, value: $v, created_at: "2026-12-04T10:00:00Z"}]' "$file" >"$file.new" && mv "$file.new" "$file" ;;
  remove)
    jq --arg u "$6" 'map(select(.uuid != $u))' "$file" >"$file.new" && mv "$file.new" "$file" ;;
  *) exit 9 ;;
esac
FAKE
cat >"$WORK/bin/curl" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "${FAKE_IP:-203.0.113.9}"
FAKE
cat >"$WORK/bin/gh" <<'FAKE'
#!/usr/bin/env bash
echo "gh $*" >>"$FAKE_DIR/gh.log"
case "$2" in
  list) echo 7 ;;
esac
FAKE
chmod +x "$WORK/bin/"*

export PATH="$WORK/bin:$PATH"
export FAKE_DIR="$WORK/state" DB_ACCESS_STATE_DIR="$WORK/cache" DB_ACCESS_SETTLE_SECONDS=0 HOME="$WORK/home"
export DB_ACCESS_CLUSTERS="[
 {\"environment\":\"test\",\"engine\":\"postgres\",\"cluster_id\":\"$TEST_ID\",\"app_id\":\"$APP\"},
 {\"environment\":\"test\",\"engine\":\"valkey\",\"cluster_id\":\"$TEST_KV\",\"app_id\":\"$APP\"},
 {\"environment\":\"prod\",\"engine\":\"postgres\",\"cluster_id\":\"$PROD_ID\",\"app_id\":\"$PROD_APP\"}]"
export DIGITALOCEAN_DB_ACCESS_TOKEN=do-secret-token-value

pass=0
fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { pass=$((pass + 1)); }
reset() { rm -rf "$FAKE_DIR" "$WORK/cache"; mkdir -p "$FAKE_DIR"; }
seed() { echo "$2" >"$FAKE_DIR/$1.json"; }
rules_len() { jq 'length' "$FAKE_DIR/$1.json"; }
app_rule() { printf '{"uuid":"u-app","type":"app","value":"%s","created_at":"2026-11-01T00:00:00Z"}' "$1"; }
run() { OUT="$("$SCRIPT" "$@" 2>&1)" && RC=0 || RC=$?; }
expect_rc() { [ "$RC" = "$1" ] || fail "$2: expected exit $1, got $RC. Output: $OUT"; }
expect_out() { case "$OUT" in *"$1"*) ;; *) fail "$2: output lacks \"$1\". Output: $OUT" ;; esac; }
refute_out() { case "$OUT" in *"$1"*) fail "$2: output must not contain \"$1\"" ;; esac; }

reset; seed "$TEST_ID" "[$(app_rule "$APP")]"
run open test postgres --yes
expect_rc 0 "open"; ok
[ "$(rules_len "$TEST_ID")" = 2 ] || fail "open should add one rule"; ok
jq -e 'any(.[]; .type == "ip_addr" and .value == "203.0.113.9/32")' "$FAKE_DIR/$TEST_ID.json" >/dev/null || fail "address rule"; ok
expect_out "3 hours" "time box notice"; ok
refute_out "do-secret-token-value" "token never printed"; ok

run close test postgres --yes
expect_rc 0 "close"; ok
[ "$(rules_len "$TEST_ID")" = 1 ] || fail "close should remove the rule"; ok
jq -e '.[0].type == "app"' "$FAKE_DIR/$TEST_ID.json" >/dev/null || fail "app rule kept"; ok

reset
run open test postgres --yes
expect_rc 0 "open on an open cluster"; expect_out "nothing needs opening" "empty set"; ok
[ "$(rules_len "$TEST_ID")" = 0 ] || fail "must not write to an open cluster"; ok

reset; seed "$TEST_ID" '[{"uuid":"x","type":"ip_addr","value":"198.51.100.1/32","created_at":"2026-12-04T10:00:00Z"}]'
run open test postgres --yes
expect_rc 1 "open without app rule"; expect_out "break-glass" "points to break-glass"; ok

reset; seed "$TEST_ID" "[$(app_rule "$APP")]"
run open test postgres --yes --address 'not-an-ip'
expect_rc 1 "invalid address"; ok

# prod guards
reset; seed "$PROD_ID" "[$(app_rule "$PROD_APP")]"
run open prod postgres --yes
expect_rc 1 "prod needs reason"; expect_out "--reason" "reason message"; ok
run open prod postgres --yes --reason "check invoice job"
expect_rc 1 "prod needs approval flag"; expect_out "--owner-approved" "approval message"; ok
[ "$(rules_len "$PROD_ID")" = 1 ] || fail "nothing written without guards"; ok
run open prod postgres --yes --reason "check invoice job" --owner-approved
expect_rc 0 "prod open with guards"; ok
grep -q "issue comment 7" "$FAKE_DIR/gh.log" || fail "prod opening recorded on the issue"; ok
grep -q "check invoice job" "$FAKE_DIR/gh.log" || fail "reason recorded"; ok

# close refuses to empty the list
reset; seed "$TEST_ID" "[$(app_rule "$APP")]"
run open test postgres --yes
jq '[.[] | select(.type == "ip_addr")]' "$FAKE_DIR/$TEST_ID.json" >"$FAKE_DIR/only.json" && mv "$FAKE_DIR/only.json" "$FAKE_DIR/$TEST_ID.json"
run close test postgres --yes
expect_rc 1 "close must not empty the list"; expect_out "empty" "explains"; ok
[ "$(rules_len "$TEST_ID")" = 1 ] || fail "list left untouched"; ok

# status flags stale and unexpected rules
reset; seed "$TEST_ID" "[$(app_rule "$APP"),
 {\"uuid\":\"old\",\"type\":\"ip_addr\",\"value\":\"198.51.100.2/32\",\"created_at\":\"2020-01-01T00:00:00Z\"},
 {\"uuid\":\"dr\",\"type\":\"droplet\",\"value\":\"42\",\"created_at\":\"2026-11-01T00:00:00Z\"}]"
seed "$TEST_KV" '[]'
run status test
expect_rc 0 "status"; expect_out "STALE" "stale flag"; expect_out "unexpected" "unexpected flag"; expect_out "standing" "standing"; expect_out "any address" "open cluster"; ok

# break-glass
reset; seed "$TEST_ID" '[]'; seed "$TEST_KV" '[]'
run break-glass test --restore-app --yes
expect_rc 0 "restore"; ok
jq -e --arg a "$APP" 'any(.[]; .type == "app" and .value == $a)' "$FAKE_DIR/$TEST_ID.json" >/dev/null || fail "app rule restored"; ok
run break-glass test --restore-app --yes
expect_out "already present" "idempotent"; ok

run break-glass test --open --yes
expect_rc 1 "open needs the extra flag"; expect_out "--confirm-open-all" "flag message"; ok
[ "$(rules_len "$TEST_ID")" = 1 ] || fail "nothing removed without the flag"; ok
run break-glass test --open --confirm-open-all --yes
expect_rc 0 "break-glass open"; [ "$(rules_len "$TEST_ID")" = 0 ] || fail "all rules removed"; ok
run break-glass test --yes
expect_rc 1 "needs a step"; ok

# not interactive and no --yes: refuses
reset; seed "$TEST_ID" "[$(app_rule "$APP")]"
run open test postgres </dev/null
expect_rc 1 "needs confirmation"; expect_out "--yes" "asks for --yes"; ok
[ "$(rules_len "$TEST_ID")" = 1 ] || fail "no change without confirmation"; ok

echo "db-access tests: $pass checks passed"

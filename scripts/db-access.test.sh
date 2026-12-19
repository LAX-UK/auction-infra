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
if [ "$1 $2" = "apps get" ]; then
  [ -z "${FAKE_FAIL_APP:-}" ] || { echo "boom" >&2; exit 1; }
  if [ -f "$FAKE_DIR/app-$3.json" ]; then cat "$FAKE_DIR/app-$3.json"; else echo "[{\"id\":\"$3\"}]"; fi
  exit 0
fi
[ "$1 $2" = "databases firewalls" ] || { echo "unexpected doctl call: $*" >&2; exit 9; }
action="$3"; id="$4"; file="$FAKE_DIR/$id.json"
[ -f "$file" ] || echo '[]' >"$file"
echo "$*" >>"$FAKE_DIR/calls.log"
case "$action" in
  list)
    [ -z "${FAKE_FAIL_LIST:-}" ] || { echo "boom" >&2; exit 1; }
    if [ -n "${FAKE_FAIL_LIST_AFTER:-}" ]; then
      n=$(($(cat "$FAKE_DIR/lists" 2>/dev/null || echo 0) + 1)); echo "$n" >"$FAKE_DIR/lists"
      [ "$n" -le "$FAKE_FAIL_LIST_AFTER" ] || { echo "boom" >&2; exit 1; }
    fi
    cat "$file" ;;
  append)
    rule="$6"; type="${rule%%:*}"; value="${rule#*:}"
    jq --arg t "$type" --arg v "$value" --arg u "u-$RANDOM$RANDOM" \
      '. + [{uuid: $u, type: $t, value: $v, created_at: "2026-12-04T10:00:00Z"}]' "$file" >"$file.new" && mv "$file.new" "$file" ;;
  remove)
    if [ -n "${FAKE_FAIL_REMOVE_NTH:-}" ]; then
      n=$(($(cat "$FAKE_DIR/removes" 2>/dev/null || echo 0) + 1)); echo "$n" >"$FAKE_DIR/removes"
      [ "$n" != "$FAKE_FAIL_REMOVE_NTH" ] || { echo "boom" >&2; exit 1; }
    fi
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
  list) [ -n "${FAKE_NO_ISSUE:-}" ] || echo 7 ;;
  create) echo "https://github.com/LAX-UK/auction-infra/issues/9" ;;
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
expect_rc 0 "restore skips unrestricted clusters"; expect_out "skipped" "says so"; ok
[ "$(rules_len "$TEST_ID")" = 0 ] || fail "an empty cluster must not be restricted by default"; ok
[ "$(rules_len "$TEST_KV")" = 0 ] || fail "valkey untouched"; ok
run break-glass test postgres --restore-app --yes
expect_rc 0 "restore with explicit engine"; ok
jq -e --arg a "$APP" 'any(.[]; .type == "app" and .value == $a)' "$FAKE_DIR/$TEST_ID.json" >/dev/null || fail "app rule restored"; ok
[ "$(rules_len "$TEST_KV")" = 0 ] || fail "other engine still untouched"; ok
run break-glass test postgres --restore-app --yes
expect_out "already present" "idempotent"; ok
run break-glass test --restore-app --include-unrestricted --yes
expect_rc 0 "restore with flag"; [ "$(rules_len "$TEST_KV")" = 1 ] || fail "flag restricts valkey too"; ok

run break-glass test --open --yes
expect_rc 1 "open needs the extra flag"; expect_out "--confirm-open-all" "flag message"; ok
[ "$(rules_len "$TEST_ID")" = 1 ] || fail "nothing removed without the flag"; ok
seed "$TEST_ID" "[$(app_rule "$APP"),
 {\"uuid\":\"a1\",\"type\":\"ip_addr\",\"value\":\"198.51.100.2/32\",\"created_at\":\"2026-12-04T10:00:00Z\"}]"
run break-glass test --open --confirm-open-all --yes
expect_rc 0 "break-glass open"; [ "$(rules_len "$TEST_ID")" = 0 ] || fail "all rules removed"; ok
removes="$(grep ' remove ' "$FAKE_DIR/calls.log" | grep "$TEST_ID" | tail -2 | awk '{print $NF}' | tr '\n' ' ')"
[ "$removes" = "a1 u-app " ] || fail "app rule must be removed last, got: $removes"; ok

# partial failure: the address removal fails, the app rule must still be there
reset; seed "$TEST_ID" "[$(app_rule "$APP"),
 {\"uuid\":\"a1\",\"type\":\"ip_addr\",\"value\":\"198.51.100.2/32\",\"created_at\":\"2026-12-04T10:00:00Z\"},
 {\"uuid\":\"a2\",\"type\":\"ip_addr\",\"value\":\"198.51.100.3/32\",\"created_at\":\"2026-12-04T10:00:00Z\"}]"
seed "$TEST_KV" '[]'
FAKE_FAIL_REMOVE_NTH=2 run break-glass test --open --confirm-open-all --yes
expect_rc 1 "partial failure stops"; expect_out "stopped" "says so"; ok
jq -e 'any(.[]; .type == "app")' "$FAKE_DIR/$TEST_ID.json" >/dev/null || fail "app rule must survive a partial failure"; ok

run break-glass test --yes
expect_rc 1 "needs a step"; ok

# not interactive and no --yes: refuses
reset; seed "$TEST_ID" "[$(app_rule "$APP")]"
run open test postgres </dev/null
expect_rc 1 "needs confirmation"; expect_out "--yes" "asks for --yes"; ok
[ "$(rules_len "$TEST_ID")" = 1 ] || fail "no change without confirmation"; ok

# a failed read is never "no rule": nothing is reported done, the state file stays
reset; seed "$TEST_ID" "[$(app_rule "$APP")]"
run open test postgres --yes
state="$WORK/cache/test-postgres.json"; [ -f "$state" ] || fail "state file written"; ok
FAKE_FAIL_LIST=1 run close test postgres --yes
expect_rc 1 "close with failed read"; refute_out "Closed." "no false success"; refute_out "already gone" "no false gone"; ok
[ -f "$state" ] || fail "state file kept after a failed read"; ok
[ "$(rules_len "$TEST_ID")" = 2 ] || fail "nothing removed on a failed read"; ok
FAKE_FAIL_LIST=1 run open test postgres --yes
expect_rc 1 "open with failed read"; refute_out "Opened" "no false open"; ok
FAKE_FAIL_LIST=1 run status test
expect_rc 1 "status with failed read"; ok
# the exit trap path (errexit off): open --wait ends, the close read fails
reset; seed "$TEST_ID" "[$(app_rule "$APP")]"
OUT="$(sleep 1 | FAKE_FAIL_LIST_AFTER=2 "$SCRIPT" open test postgres --yes --wait 2>&1)" || true
refute_out "Closed." "trap path: no false success"; refute_out "already gone" "trap path: no false gone"
expect_out "could not read" "trap path: explicit failure"; ok
[ -f "$state" ] || fail "state file kept on the trap path"; ok

# address validation
reset; seed "$TEST_ID" "[$(app_rule "$APP")]"
run open test postgres --yes --address 999.1.1.1
expect_rc 1 "octet out of range"; expect_out "not an IPv4" "message"; ok
run open test postgres --yes --address 1.2.3
expect_rc 1 "too few octets"; ok

# status tolerates a rule without created_at
reset; seed "$TEST_ID" "[$(app_rule "$APP"), {\"uuid\":\"n\",\"type\":\"ip_addr\",\"value\":\"198.51.100.9/32\"}]"; seed "$TEST_KV" '[]'
run status test
expect_rc 0 "status without created_at"; expect_out "age unknown" "flagged"; ok

# prod action creates the rolling issue when it is missing
reset; seed "$PROD_ID" "[$(app_rule "$PROD_APP")]"
FAKE_NO_ISSUE=1 run open prod postgres --yes --reason "why" --owner-approved
expect_rc 0 "prod open without issue"; grep -q "issue create" "$FAKE_DIR/gh.log" || fail "creates the rolling issue"; ok
grep -q "issue comment 9" "$FAKE_DIR/gh.log" || fail "comments on the created issue"; ok

# ---- apps that reach their databases over the VPC: egress rules are standing ----
# Documentation addresses only.
EG=10.114.0.5
EG2=10.114.0.6
seed_app() { echo "$2" >"$FAKE_DIR/app-$1.json"; }
eg_rule() { printf '{"uuid":"%s","type":"ip_addr","value":"%s","created_at":"2026-11-01T00:00:00Z"}' "$1" "$2"; }
app_with() { printf '[{"id":"x","vpc":{"egress_ips":%s}}]' "$1"; }

# open: an egress rule alone is enough (object form, /32 on the rule)
reset; seed "$TEST_ID" "[$(eg_rule e1 "$EG/32")]"; seed_app "$APP" "$(app_with "[{\"ip\":\"$EG\"}]")"
run open test postgres --yes
expect_rc 0 "open with egress rule only"; refute_out "$EG" "open never prints the egress address"; ok
[ "$(rules_len "$TEST_ID")" = 2 ] || fail "open adds one rule in egress mode"; ok
# plain string entries and a bare rule value
reset; seed "$TEST_ID" "[$(eg_rule e1 "$EG")]"; seed_app "$APP" "$(app_with "[\"$EG/32\"]")"
run open test postgres --yes
expect_rc 0 "open with string entry and bare rule"; ok
# every egress address must be present
reset; seed "$TEST_ID" "[$(eg_rule e1 "$EG")]"; seed_app "$APP" "$(app_with "[\"$EG\",\"$EG2\"]")"
run open test postgres --yes
expect_rc 1 "open with one egress rule missing"; expect_out "egress address rule is missing" "names the kind"
refute_out "$EG" "error never prints an address"; ok
[ "$(rules_len "$TEST_ID")" = 1 ] || fail "nothing written when the egress set is incomplete"; ok
# the app rule alone still admits open, even in egress mode
reset; seed "$TEST_ID" "[$(app_rule "$APP")]"; seed_app "$APP" "$(app_with "[\"$EG\"]")"
run open test postgres --yes
expect_rc 0 "app rule still accepted by open"; ok
# public addresses are ignored: today's behaviour
reset; seed "$TEST_ID" "[$(eg_rule e1 198.51.100.1)]"; seed_app "$APP" "$(app_with "[\"198.51.100.1\"]")"
run open test postgres --yes
expect_rc 1 "public egress entry ignored"; expect_out "standing app rule is missing" "old message"; ok
# no VPC at all: today's behaviour
reset; seed "$TEST_ID" "[$(eg_rule e1 "$EG")]"; seed_app "$APP" '[{"id":"x"}]'
run open test postgres --yes
expect_rc 1 "app without a VPC keeps app-rule behaviour"; expect_out "standing app rule is missing" "old message"; ok
# an unreadable app is not "no egress"
FAKE_FAIL_APP=1 run open test postgres --yes
expect_rc 1 "app read failure"; expect_out "could not read the egress" "explicit failure"; ok

# status: egress rules are standing and never shown
reset; seed "$TEST_ID" "[$(eg_rule e1 "$EG/32"),$(app_rule "$APP")]"; seed "$TEST_KV" '[]'
seed_app "$APP" "$(app_with "[{\"ip\":\"$EG\"}]")"
run status test
expect_rc 0 "status in egress mode"; expect_out "app egress address (value not shown)" "label"; expect_out "standing" "standing"
refute_out "$EG" "status never prints the egress address"; refute_out "warning" "no warning when complete"
expect_out "does not admit the app" "app rule flagged"; ok
reset; seed "$TEST_ID" "[$(app_rule "$APP")]"; seed "$TEST_KV" '[]'; seed_app "$APP" "$(app_with "[\"$EG\"]")"
run status test
expect_out "egress address rule is missing" "missing warning"; refute_out "$EG" "no address in warning"; ok

# break-glass --restore-app in egress mode
reset; seed "$TEST_ID" "[$(eg_rule e1 "$EG")]"; seed_app "$APP" "$(app_with "[\"$EG\",\"$EG2\"]")"
run break-glass test postgres --restore-app --yes
expect_rc 0 "restore egress"; refute_out "$EG" "restore never prints an address"; expect_out "values not shown" "prompt"
[ "$(rules_len "$TEST_ID")" = 2 ] || fail "only the missing address is added"
jq -e 'any(.[]; .type == "ip_addr" and .value == "10.114.0.6") and (any(.[]; .type == "app") | not)' "$FAKE_DIR/$TEST_ID.json" >/dev/null || fail "egress rule restored, no app rule"; ok
run break-glass test postgres --restore-app --yes
expect_out "already present" "idempotent in egress mode"; [ "$(rules_len "$TEST_ID")" = 2 ] || fail "no duplicate"; ok
# prod: recorded on the issue without the address
reset; seed "$PROD_ID" "[$(eg_rule e1 198.51.100.7)]"; seed_app "$PROD_APP" "$(app_with "[\"$EG\"]")"
run break-glass prod postgres --restore-app --yes --reason "restore egress" --owner-approved
expect_rc 0 "prod restore egress"; grep -q "issue comment 7" "$FAKE_DIR/gh.log" || fail "recorded"
grep -q "$EG" "$FAKE_DIR/gh.log" && fail "issue text must not carry the address"; ok
# unreadable app: no restore
reset; seed "$TEST_ID" "[$(eg_rule e1 198.51.100.7)]"
FAKE_FAIL_APP=1 run break-glass test postgres --restore-app --yes
expect_rc 1 "restore with unreadable app"; [ "$(rules_len "$TEST_ID")" = 1 ] || fail "nothing written"; ok
# --open removes the egress rule last
reset; seed "$TEST_ID" "[$(eg_rule e1 "$EG/32"),
 {\"uuid\":\"a1\",\"type\":\"ip_addr\",\"value\":\"198.51.100.2/32\",\"created_at\":\"2026-12-04T10:00:00Z\"}]"
seed_app "$APP" "$(app_with "[\"$EG\"]")"
run break-glass test postgres --open --confirm-open-all --yes
expect_rc 0 "open all in egress mode"
removes="$(grep ' remove ' "$FAKE_DIR/calls.log" | grep "$TEST_ID" | tail -2 | awk '{print $NF}' | tr '\n' ' ')"
[ "$removes" = "a1 e1 " ] || fail "egress rule must be removed last, got: $removes"; ok

echo "db-access tests: $pass checks passed"

#!/bin/bash
# Compiles into a temporary folder, runs the self-test, then the command line against made-up session files.
# Opens no window and reads nothing from your real Codex folder or settings.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
BIN="$TMP/wingman-af"
swiftc -swift-version 5 -target "$(uname -m)-apple-macos14.0" Sources/*.swift -o "$BIN"
export WINGMAN_STATE_DIR="$TMP/state" CODEX_HOME="$TMP/codex"
"$BIN" --self-test

fail() { echo "FAIL: $1" >&2; exit 1; }
equals() { [ "$1" = "$2" ] || fail "$3: got [$1]"; }
# refuses <part of the expected message> <arguments>: the command must exit 1 for that reason.
refuses() {
    local want=$1 status=0 said
    shift
    said=$("$BIN" "$@" 2>&1) || status=$?
    [[ $status == 1 && $said == *"$want"* ]] || fail "$*: status $status, said [$said]"
}

# Four made-up session ids, new on every run.
A=$(uuidgen) B=$(uuidgen) C=$(uuidgen) D=$(uuidgen)
mkdir -p "$CODEX_HOME/sessions/2000/01/01" "$CODEX_HOME/sessions/2000/01/02"
index() { printf '{"id":"%s","thread_name":"%s"}\n' "$1" "$2"; }
{ index $A "Old name"; index $B "Twice"; index $C "Twice"; index $A "Example task"; printf '{"id":'; } > "$CODEX_HOME/session_index.jsonl"
MARK='"internal_chat_message_metadata_passthrough":{"content_item_kinds":["user.text"]},'
message() { printf '{"type":"response_item","payload":{"type":"message","role":"%s",%s"content":[{"type":"input_text","text":"%s"}]}}\n' "$1" "$2" "$3"; }
{ message user "$MARK" "first ask"; message user "" "added context"; message assistant "$MARK" "reply"; echo 'not json'; } > "$CODEX_HOME/sessions/2000/01/01/rollout-2000-01-01-$A.jsonl"
message user "$MARK" "second\\u001b ask" > "$CODEX_HOME/sessions/2000/01/02/rollout-2000-01-02-${A}_part2.jsonl"
# Both sessions called "Twice" have a transcript, so only the shared name can be why it is refused.
for id in $B $C; do message user "$MARK" "other ask" > "$CODEX_HOME/sessions/2000/01/01/rollout-2000-01-01-$id.jsonl"; done

WANT=$(printf 'session %s prompts 2\n- first ask\n- second ask' $A)
equals "$("$BIN" --prompts "Example task")" "$WANT" "prompts by name, across two files, without control characters"
equals "$("$BIN" --prompts $A)" "$WANT" "prompts by id"
refuses "No Codex session is named" --prompts "Old name"
refuses "More than one Codex session" --prompts "Twice"
refuses "No Codex session is named" --prompts "Missing"
refuses "No transcript file" --prompts $D
refuses "No transcript file" --pin $D
equals "$("$BIN" --sessions | head -1)" "$A  Example task" "newest session first, under its latest name"

"$BIN" --render-preview "Example task" "$TMP/drawn"
for name in pane pane-tall strip; do [ -s "$TMP/drawn/$name.png" ] || fail "--render-preview wrote no $name.png"; done
[ "$(wc -c < "$TMP/drawn/pane.png")" -gt 10000 ] || fail "the drawn pane looks empty"

equals "$("$BIN" --apps)" "com.openai.codex" "default app"
"$BIN" --apps add com.example.editor
"$BIN" --apps remove com.openai.codex
equals "$("$BIN" --apps list)" "com.example.editor" "edited apps"
"$BIN" --pin "Example task"
"$BIN" --side left
grep -q "$A" "$WINGMAN_STATE_DIR/settings.json" || fail "pin not saved"
grep -q '"side" : "left"' "$WINGMAN_STATE_DIR/settings.json" || fail "side not saved"
"$BIN" --follow-title
if grep -q pinnedSession "$WINGMAN_STATE_DIR/settings.json"; then fail "pin not cleared"; fi
equals "$(stat -f %Lp "$WINGMAN_STATE_DIR/settings.json")" "600" "settings are private to the user"
refuses "unrecognised command" --side up
refuses "unrecognised command" --nonsense
echo 'broken' > "$WINGMAN_STATE_DIR/settings.json"
refuses "wingman-af: " --apps
refuses "wingman-af: " --side right
# With unreadable settings the app exits before opening anything, so these are safe even if they regress.
refuses "unrecognised command" sessions
refuses "unrecognised command" -h
equals "$(cat "$WINGMAN_STATE_DIR/settings.json")" "broken" "an unreadable settings file is left alone"
echo "command line: passed"

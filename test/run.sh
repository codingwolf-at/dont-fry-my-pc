#!/bin/bash
# Self-check for the hooks: fakes pgrep/pmset so no simulator or emulator is needed.
# Run: bash test/run.sh
root="$(cd "$(dirname "$0")/.." && pwd)"
stub="$(mktemp -d)"
trap 'rm -rf "$stub"' EXIT

# Fake pgrep: succeeds when its last argument appears in $FAKE_RUNNING.
cat >"$stub/pgrep" <<'EOF'
#!/bin/bash
for a; do last="$a"; done
case "$FAKE_RUNNING" in *"$last"*) exit 0 ;; esac
exit 1
EOF
# Fake pmset: hot when $FAKE_HOT is set.
cat >"$stub/pmset" <<'EOF'
#!/bin/bash
if [ -n "$FAKE_HOT" ]; then echo "CPU_Speed_Limit = 70"; else echo "Note: No thermal warning level has been recorded"; fi
EOF
chmod +x "$stub"/*
export PATH="$stub:$PATH" HOME="$stub" # HOME: ignore any user patterns override

fail=0
check() { # name, expected (ask|silent), command, FAKE_RUNNING, FAKE_HOT
  local out
  out="$(printf '{"tool_name":"Bash","tool_input":{"command":"%s"}}' "$3" |
    FAKE_RUNNING="$4" FAKE_HOT="$5" "$root/hooks/heavy-check.sh")"
  local got=silent
  case "$out" in *'"permissionDecision":"ask"'*) got=ask ;; esac
  if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: expected $2, got $got: $out"; fail=1; fi
}

check "light command, emulator running"   silent "ls -la"                        "qemu-system" ""
check "ios build, idle"                   silent "npx expo run:ios"              ""            ""
check "ios build, emulator running"       ask    "npx expo run:ios"              "qemu-system" ""
check "ios build, gradle daemon"          ask    "yarn ios"                      "GradleDaemon" ""
check "ios build, own simulator booted"   silent "npx expo run:ios"              "launchd_sim" ""
check "ios build, xcodebuild running"     ask    "xcodebuild -scheme App build"  "xcodebuild"  ""
check "android build, simulator booted"   ask    "./gradlew assembleDebug"       "launchd_sim" ""
check "gradle stop is not a build"        silent "./gradlew --stop"              "launchd_sim" ""
check "android build, hot"                ask    "npm run android"               ""            1
check "yarn iosx is not ios"              silent "yarn iosx"                     "qemu-system" ""

left="$(echo '{}' | FAKE_RUNNING="launchd_sim GradleDaemon" "$root/hooks/leftovers.sh")"
case "$left" in *"iOS Simulator, Gradle daemon"*) echo "ok   leftovers lists running things" ;; *) echo "FAIL leftovers: $left"; fail=1 ;; esac
left="$(echo '{}' | FAKE_RUNNING="" "$root/hooks/leftovers.sh")"
[ -z "$left" ] && echo "ok   leftovers silent when idle" || { echo "FAIL leftovers not silent: $left"; fail=1; }

exit $fail

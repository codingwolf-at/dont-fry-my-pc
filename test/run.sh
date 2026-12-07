#!/bin/bash
# Self-check for the hooks: fakes pgrep/pmset so no simulator or emulator is needed.
# Run: bash test/run.sh
root="$(cd "$(dirname "$0")/.." && pwd)"
stub="$(mktemp -d)"
trap 'rm -rf "$stub"' EXIT

# Fake pgrep: $FAKE_RUNNING holds one fake command line per line; the last argument is the regex.
# It prints a fake PID per match: 100 plus the line number.
cat >"$stub/pgrep" <<'EOF'
#!/bin/bash
for a; do last="$a"; done
[ -n "$FAKE_RUNNING" ] || exit 1
m="$(printf '%s\n' "$FAKE_RUNNING" | grep -nE -- "$last")" || exit 1
printf '%s\n' "$m" | awk -F: '{ print 100 + $1 }'
EOF
# Fake pmset: hot when $FAKE_HOT is set. $FAKE_NOTOOLS makes pmset and sysctl act missing.
cat >"$stub/pmset" <<'EOF'
#!/bin/bash
[ -n "$FAKE_NOTOOLS" ] && exit 127
if [ -n "$FAKE_HOT" ]; then echo "CPU_Speed_Limit = 70"; else echo "Note: No thermal warning level has been recorded"; fi
EOF
# Fake sysctl (macOS load and memory pressure) and getconf ($FAKE_CORES cores, default 8).
cat >"$stub/sysctl" <<'EOF'
#!/bin/bash
[ -n "$FAKE_NOTOOLS" ] && exit 127
case "$2" in
  vm.loadavg) echo "{ ${FAKE_LOAD:-0.50} 0.40 0.30 }" ;;
  kern.memorystatus_vm_pressure_level) echo "${FAKE_MEM:-1}" ;;
  *) exit 1 ;;
esac
EOF
printf '#!/bin/bash\necho "${FAKE_CORES-8}"\n' >"$stub/getconf"
# Fake ps: $FAKE_PS holds "pid ppid %cpu command line" lines.
printf '#!/bin/bash\nprintf "%%s\\n" "$FAKE_PS"\n' >"$stub/ps"
chmod +x "$stub"/*
# DFMP_PROCFS: no fake /proc, so the macOS paths run; the Linux checks below point it at fake files.
export PATH="$stub:$PATH" HOME="$stub" DFMP_PROCFS="$stub/no-proc" # HOME: ignore any user patterns override
export CLAUDE_PLUGIN_DATA="$stub/data" TMPDIR="$stub" # leftovers state stays in the stub
# shellcheck disable=SC2046 # one variable name per word
unset $(env | sed -n 's/^\(CLAUDE_PLUGIN_OPTION_[A-Za-z0-9_]*\)=.*/\1/p') # settings: defaults unless a check sets one
export CLAUDE_PLUGIN_OPTION_MODE=ask # the 0.2.0 checks; modes slow and rules are checked further down

emu="qemu-system-aarch64 -avd Pixel_8"
gradle="java -cp gradle-launcher.jar org.gradle.launcher.daemon.bootstrap.GradleDaemon 8.5"
sim="/Library/Developer/CoreSimulator/launchd_sim /Users/x/Library/Developer/CoreSimulator"
xcb="/usr/bin/xcodebuild -scheme App build"
metro="node /app/node_modules/.bin/expo start"
rustc="/Users/x/.cargo/bin/rustc --crate-name app"
pw="node /app/node_modules/.bin/playwright test"
dock="docker compose up"

fail=0
check() { # name, expected (ask|silent), command, FAKE_RUNNING, FAKE_HOT
  local out
  out="$(printf '{"tool_name":"Bash","tool_input":{"command":"%s"}}' "$3" |
    FAKE_RUNNING="$4" FAKE_HOT="$5" "$root/hooks/heavy-check.sh")"
  local got=silent
  case "$out" in *'"permissionDecision":"ask"'*) got=ask ;; esac
  if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: expected $2, got $got: $out"; fail=1; fi
}

check "light command, emulator running"   silent "ls -la"                        "$emu"    ""
check "ios build, idle"                   silent "npx expo run:ios"              ""        ""
check "ios build, emulator running"       ask    "npx expo run:ios"              "$emu"    ""
check "ios build, gradle daemon"          ask    "yarn ios"                      "$gradle" ""
check "ios build, own simulator booted"   silent "npx expo run:ios"              "$sim"    ""
check "ios build, xcodebuild running"     ask    "xcodebuild -scheme App build"  "$xcb"    ""
check "ios build, only Metro running"     silent "npx expo run:ios"              "$metro"  ""
check "android build, simulator booted"   ask    "./gradlew assembleDebug"       "$sim"    ""
check "android build, own gradle daemon"  silent "./gradlew assembleDebug"       "$gradle" ""
check "gradle stop is not a build"        silent "./gradlew --stop"              "$sim"    ""
check "android build, hot"                ask    "npm run android"               ""        1
check "yarn iosx is not ios"              silent "yarn iosx"                     "$emu"    ""
check "ios build, docker build running"   ask    "npx expo run:ios"              "$dock"   ""
check "docker compose -f up, simulator"   ask    "docker compose -f dev.yml up"  "$sim"    ""
check "docker ps is not heavy"            silent "docker ps"                     "$sim"    ""
check "cargo build, own rustc running"    silent "cargo build --release"         "$rustc"  ""
check "cargo build, playwright running"   ask    "cargo build --release"         "$pw"     ""
check "playwright, playwright running"    ask    "npx playwright test"           "$pw"     ""
check "echo mentioning ios build"         silent "echo npx expo run:ios"         "$emu"    ""
check "git commit message mentions build" silent "git commit -m 'fix run:ios'"   "$emu"    ""
check "grep for xcodebuild"               silent "grep -rn xcodebuild ios/"      "$emu"    ""
check "echo then ios build"               ask    "echo go && npx expo run:ios"   "$emu"    ""
check "env var before ios build"          ask    "CI=1 npx expo run:ios"         "$emu"    ""

# General dev work in the default patterns.conf. Each line: expected group ("-" = light) and the command.
# Run with every awk found here (macOS awk; mawk, gawk or busybox where installed: CI's Ubuntu awk is mawk).
awks="awk" && for a in mawk gawk; do command -v $a >/dev/null && awks="$awks $a"; done
command -v busybox >/dev/null && awks="$awks busybox_awk" && busybox_awk() { busybox awk "$@"; }
while read -r want c; do
  [ -n "$want" ] || continue
  for a in $awks; do
    got="$(DFMP_CMD="$c" "$a" -f "$root/hooks/match.awk" "$root/patterns.conf")" || got=-
    [ "$got" = "$want" ] && echo "ok   match ($a): $c: $want" || { echo "FAIL match ($a): $c: expected $want, got $got"; fail=1; }
  done
done <<'EOF'
test    npm test
test    yarn test
test    pnpm test
test    bun test
test    npm run test:unit
test    npm run test-e2e
test    npx jest
test    pnpm exec vitest run
test    vitest
test    ./node_modules/.bin/jest
test    (npx jest)
test    CI=1 npm test
test    pytest -x tests/
test    python -m pytest
test    uv run pytest
test    go test ./...
test    dotnet test
test    bundle exec rspec
test    php artisan test
test    python manage.py test
test    composer test
test    node --test
test    ctest --output-on-failure
check   npx tsc --noEmit
check   tsc -p .
check   eslint .
check   npm run typecheck
check   pnpm lint
check   yarn lint:fix
check   mypy src
check   ruff check .
check   go vet ./...
check   golangci-lint run
check   rubocop
check   phpstan analyse
build   npm run build
build   yarn build
build   next build
build   vite build
build   webpack --mode production
build   go build ./...
build   mvn package
build   ./mvnw verify
build   gradle build
build   make
build   make -j4 all
build   cmake --build build
build   bazel build //...
build   dotnet build
build   turbo run build
build   nx run web:build
build   pnpm -r build
build   pnpm --filter web dev
build   yarn workspaces foreach -A run build
build   npm run build -ws
test    turbo test --filter=web
test    nx affected -t test
test    lerna run test
check   nx run-many -t lint
install npm ci
install npm install
install npm i -D vitest
install pnpm install
install yarn install
install yarn
install bun install
install pip install -r requirements.txt
install python3 -m pip install foo
install uv sync
install poetry install
install bundle install
install bundle
install composer install
build   npx react-router build
install go mod download
install dotnet restore
rust    cargo test
browser npx playwright test
-       npm test --help
-       npx jest -h
-       npm run
-       tsc --version
-       go version
-       make -n
-       (make -n all)
-       pip --version
-       docker ps
-       cat jest.config.js
-       ls node_modules/.bin/jest
-       git commit -m "fix jest"
-       command -v tsc
-       cd web
-       npm run i18n:extract
-       npm info react
-       cmake -S . -B build
-       ./gradlew --stop
-       yarn iosx
EOF

# Running-process lines for general dev work, the way the leftover report lists them (fake pgrep, grep -E).
# Editor helpers (tsserver, ESLint server, eslint_d, dmypy, pyright-langserver) and the plugin's own scripts are
# not listed; neither is Claude's shell wrapping a command, nor a daemon that idles (turbo daemon, Nx daemon).
while IFS='|' read -r want p; do
  [ -n "$p" ] || continue
  # shellcheck source=hooks/lib.sh
  got="$(here="$root/hooks" && . "$root/hooks/lib.sh" && FAKE_RUNNING="$p" running | paste -sd, -)"
  [ "$got" = "$want" ] && echo "ok   running: $p: ${want:-nothing}" || { echo "FAIL running: $p: expected '$want', got '$got'"; fail=1; }
done <<'EOF'
Test runner|node /app/node_modules/.bin/jest --ci
Test runner|node /app/node_modules/.bin/jest --watch
Test runner|node /app/node_modules/.bin/vitest
Test runner|/usr/bin/python3 /app/.venv/bin/pytest -x
Test runner|python3 -m pytest
Test runner|go test ./...
Typecheck or lint|node /app/node_modules/.bin/tsc --watch
Typecheck or lint|node /app/node_modules/.bin/eslint .
Typecheck or lint|/app/.venv/bin/mypy src
Build|node /app/node_modules/.bin/webpack --mode production
Build|node /app/node_modules/vite/bin/vite.js build
Build|node /app/node_modules/.bin/../@react-router/dev/bin.cjs build
Build|/usr/bin/make -j4
Build|/usr/bin/java -cp /opt/maven/boot/plexus-classworlds-2.7.0.jar org.codehaus.plexus.classworlds.launcher.Launcher package
Build|/x/node_modules/turbo-darwin-arm64/bin/turbo run build
Vite dev server|node /app/node_modules/.bin/vite --port 5173
Next.js server|next-server (v14.2.3)
webpack dev server|node /app/node_modules/.bin/webpack serve
Dev script|npm run dev
Dev script|node /opt/homebrew/bin/pnpm dev
Dev script|node /opt/homebrew/bin/pnpm --filter=web dev
Dev script|node /opt/homebrew/bin/pnpm --filter live dev
Dev script|npm --prefix web run dev
Dev script|node /usr/local/bin/yarn workspace web dev
Framework dev server|node /app/node_modules/.bin/../@react-router/dev/bin.cjs dev --port 3000
Framework dev server|node /app/node_modules/.bin/react-router dev
Framework dev server|python manage.py runserver
File watcher|node /app/node_modules/.bin/nodemon src/index.js
File watcher|node --watch src/index.js
|node /app/node_modules/typescript/lib/tsserver.js --serverMode partialSemantic
|/x/Code Helper (Plugin) /x/.vscode/extensions/dbaeumer.vscode-eslint-3.0.10/server/out/eslintServer.js --node-ipc
|/Users/x/.local/bin/eslint_d start
|node /opt/homebrew/bin/pnpm --filter=web add dev
|node /opt/homebrew/bin/pnpm add -D watch
|node /app/node_modules/.bin/../@react-router/dev/bin.cjs typegen
|/usr/bin/python3 -m mypy.dmypy start
|pyright-langserver --stdio
|/bin/bash /x/dont-fry-my-pc/hooks/heavy-check.sh
|/bin/zsh -c source /x/snap.sh && eval 'npx tsc --noEmit' < /dev/null && pwd -P >| /tmp/c
|/x/node_modules/turbo-darwin-arm64/bin/turbo daemon
|node /app/node_modules/nx/src/daemon/server/start.js
EOF
jest="node /app/node_modules/.bin/jest --ci"
vite="node /app/node_modules/.bin/vite"
check "second test run while one runs"    ask    "npx vitest run"                "$jest"   ""
check "build while a test run runs"       ask    "npm run build"                 "$jest"   ""
check "test run, only a dev server"       silent "npm test"                      "$vite"   ""
check "light command, test run running"   silent "ls src"                        "$jest"   ""

# Strain signals: each alone asks and names itself; quiet and missing tools stay silent.
strain() { # name, expected reason text ("" = silent), env assignments...
  local name="$1" want="$2" out err
  shift 2
  out="$(printf '{"tool_input":{"command":"npm run android"}}' | env "$@" "$root/hooks/heavy-check.sh" 2>"$stub/err")"
  err="$(cat "$stub/err")"
  if [ -n "$err" ]; then echo "FAIL $name: stderr: $err"; fail=1
  elif [ -z "$want" ] && [ -z "$out" ]; then echo "ok   $name"
  elif [ -n "$want" ] && case "$out" in *"$want"*) true ;; *) false ;; esac; then echo "ok   $name"
  else echo "FAIL $name: expected '${want:-silent}', got: $out"; fail=1; fi
}
lin="$stub/linux" && mkdir -p "$lin/quiet" "$lin/load" "$lin/mem"
printf '0.50 0.40 0.30 1/200 1234\n' | tee "$lin/quiet/loadavg" "$lin/mem/loadavg" >/dev/null
printf '9.20 7.00 5.00 9/200 1234\n' >"$lin/load/loadavg"
printf 'MemTotal:       16000000 kB\nMemFree:  1000000 kB\nMemAvailable:    8000000 kB\n' | tee "$lin/quiet/meminfo" "$lin/load/meminfo" >/dev/null
printf 'MemTotal:       16000000 kB\nMemFree:  100000 kB\nMemAvailable:     800000 kB\n' >"$lin/mem/meminfo"

strain "macOS quiet"                  ""                                   FAKE_LOAD=3.5
strain "macOS throttling"             "thermal or performance throttling"  FAKE_HOT=1
strain "macOS high load"              "high CPU load: 9.10 on 8 cores"     FAKE_LOAD=9.10
strain "macOS memory pressure"        "memory pressure"                    FAKE_MEM=2
strain "no pmset or sysctl"           ""                                   FAKE_NOTOOLS=1
strain "Linux quiet"                  ""                                   FAKE_NOTOOLS=1 DFMP_PROCFS="$lin/quiet"
strain "Linux high load"              "high CPU load: 9.20 on 8 cores"     FAKE_NOTOOLS=1 DFMP_PROCFS="$lin/load"
strain "Linux low memory"             "memory pressure: 5% available"      FAKE_NOTOOLS=1 DFMP_PROCFS="$lin/mem"

left="$(echo '{}' | FAKE_RUNNING="$sim
$gradle
$metro" "$root/hooks/leftovers.sh")"
case "$left" in *"iOS Simulator, Gradle daemon, Metro/Expo dev server"*) echo "ok   leftovers lists running things" ;; *) echo "FAIL leftovers: $left"; fail=1 ;; esac
left="$(echo '{}' | FAKE_RUNNING="" "$root/hooks/leftovers.sh")"
[ -z "$left" ] && echo "ok   leftovers silent when idle" || { echo "FAIL leftovers not silent: $left"; fail=1; }

# Leftovers per session: report a list once, again only when it changes. Sessions don't share state.
stop() { # name, expected text ("" = silent), session id, FAKE_RUNNING
  local out err
  out="$(printf '{"session_id":"%s","stop_hook_active":false}' "$3" | FAKE_RUNNING="$4" "$root/hooks/leftovers.sh" 2>"$stub/err")"
  err="$(cat "$stub/err")"
  if [ -n "$err" ]; then echo "FAIL $1: stderr: $err"; fail=1
  elif [ -z "$2" ] && [ -z "$out" ]; then echo "ok   $1"
  elif [ -n "$2" ] && case "$out" in *"still running: $2."*) true ;; *) false ;; esac; then echo "ok   $1"
  else echo "FAIL $1: expected '${2:-silent}', got: $out"; fail=1; fi
}
stop "leftovers: first report"         "Metro/Expo dev server"                 s1 "$metro"
stop "leftovers: same list silent"     ""                                      s1 "$metro"
stop "leftovers: other session"        "Metro/Expo dev server"                 s2 "$metro"
stop "leftovers: list grows"           "iOS Simulator, Metro/Expo dev server"  s1 "$sim
$metro"
stop "leftovers: list shrinks"         "Metro/Expo dev server"                 s1 "$metro"
stop "leftovers: empty silent"         ""                                      s1 ""
stop "leftovers: back after empty"     "Metro/Expo dev server"                 s1 "$metro"
CLAUDE_PLUGIN_DATA=/dev/null/x stop "leftovers: state unwritable" "Metro/Expo dev server" s3 "$metro"

# A user override replaces the defaults, and its labels are escaped in the JSON.
mkdir -p "$stub/.claude/dont-fry-my-pc"
printf 'cmd mine heavy-thing\nproc other My "big" job = bigjob\n' >"$stub/.claude/dont-fry-my-pc/patterns.conf"
out="$(printf '{"tool_input":{"command":"heavy-thing"}}' | FAKE_RUNNING="bigjob" "$root/hooks/heavy-check.sh")"
case "$out" in *'My \"big\" job'*) echo "ok   user override, label escaped" ;; *) echo "FAIL user override: $out"; fail=1 ;; esac

# Settings: switches, rule sets, and thresholds (a bad value keeps the default, silently).
rm -rf "$stub/.claude" # back to the default patterns
strain "threshold: load per core 0.25"  "high CPU load: 3.5 on 8 cores"      FAKE_LOAD=3.5 CLAUDE_PLUGIN_OPTION_STRAIN_LOAD_PER_CORE=0.25
strain "threshold: bad load per core"   ""                                   FAKE_LOAD=3.5 CLAUDE_PLUGIN_OPTION_STRAIN_LOAD_PER_CORE='1;rm x'
strain "threshold: bad load, default"   "high CPU load: 9.10 on 8 cores"     FAKE_LOAD=9.10 CLAUDE_PLUGIN_OPTION_STRAIN_LOAD_PER_CORE=abc
strain "threshold: mem level 4"         ""                                   FAKE_MEM=2 CLAUDE_PLUGIN_OPTION_STRAIN_MEM_LEVEL=4
strain "threshold: bad mem level"       "memory pressure"                    FAKE_MEM=2 CLAUDE_PLUGIN_OPTION_STRAIN_MEM_LEVEL=2.5
strain "threshold: Linux mem 3%"        ""                                   FAKE_NOTOOLS=1 DFMP_PROCFS="$lin/mem" CLAUDE_PLUGIN_OPTION_STRAIN_MEM_AVAIL_PCT=3
strain "threshold: bad Linux mem"       "memory pressure: 5% available"      FAKE_NOTOOLS=1 DFMP_PROCFS="$lin/mem" CLAUDE_PLUGIN_OPTION_STRAIN_MEM_AVAIL_PCT=-1
strain "ask_prompt off, mode unset"     ""                                   FAKE_HOT=1 CLAUDE_PLUGIN_OPTION_MODE= CLAUDE_PLUGIN_OPTION_ASK_PROMPT=false
strain "ask_prompt off, mode ask wins"  "thermal or performance throttling"  FAKE_HOT=1 CLAUDE_PLUGIN_OPTION_ASK_PROMPT=false
strain "ask_prompt junk stays on"       "thermal or performance throttling"  FAKE_HOT=1 CLAUDE_PLUGIN_OPTION_MODE= CLAUDE_PLUGIN_OPTION_ASK_PROMPT=maybe
stop "leftover_report on (default)"     "Metro/Expo dev server"                 s4 "$metro"
CLAUDE_PLUGIN_OPTION_LEFTOVER_REPORT=false stop "leftover_report off" "" s5 "$metro"

rules() { # name, settings (env assignments, may be empty), wanted sets, unwanted sets
  local out err s ok=1
  out="$(env $2 "$root/hooks/rules.sh" 2>"$stub/err")"
  err="$(cat "$stub/err")"
  [ -n "$err" ] && ok=0
  for s in $3; do grep -q "^## $s" "$root/rules.md" || continue; case "$out" in *"$(awk -v s="## $s" '$0 == s { getline; print; exit }' "$root/rules.md")"*) ;; *) ok=0 ;; esac; done
  for s in $4; do case "$out" in *"$(awk -v s="## $s" '$0 == s { getline; print; exit }' "$root/rules.md")"*) ok=0 ;; esac; done
  case "$out" in *"## "*) ok=0 ;; esac
  if [ $ok = 1 ]; then echo "ok   $1"; else echo "FAIL $1: stderr: $err; out: $out"; fail=1; fi
}
rules "rules: default core only"     ""                                        "core" "mobile strict"
rules "rules: all three sets"        "CLAUDE_PLUGIN_OPTION_RULE_SETS=core,mobile,strict" "core mobile strict" ""
d="$(sed -n 's/.*RULE_SETS:-\([a-z,]*\)}.*/\1/p' "$root/hooks/rules.sh")"
grep -A4 '"rule_sets"' "$root/.claude-plugin/plugin.json" | grep -q "\"default\": \"$d\"" && [ "$d" = core ] &&
  echo "ok   rules: default core in hook and plugin.json" || { echo "FAIL rules: default '$d' differs from plugin.json"; fail=1; }
rules "rules: core,strict"           "CLAUDE_PLUGIN_OPTION_RULE_SETS=core,strict" "core strict" "mobile"
rules "rules: messy list"            "CLAUDE_PLUGIN_OPTION_RULE_SETS=Mobile;_bogus\\" "mobile" "core strict"
out="$(CLAUDE_PLUGIN_OPTION_RULE_BLOCK=false "$root/hooks/rules.sh" 2>&1)"
[ -z "$out" ] && echo "ok   rules: rule_block off" || { echo "FAIL rules: rule_block off: $out"; fail=1; }

# Cool down status script: strain line, numbered list with group and PIDs, builds marked.
cool() { # name, expected text, env assignments (FAKE_RUNNING, ...)
  local name="$1" want="$2" out err
  shift 2
  out="$(env "$@" "$root/skills/cooldown/status.sh" 2>"$stub/err")"
  err="$(cat "$stub/err")"
  if [ -n "$err" ]; then echo "FAIL $name: stderr: $err"; fail=1
  elif case "$out" in *"$want"*) true ;; *) false ;; esac; then echo "ok   $name"
  else echo "FAIL $name: expected '$want', got: $out"; fail=1; fi
}
cool "cooldown: idle"            "Strain: none, the machine is fine
Running: nothing heavy"                                     FAKE_RUNNING=
cool "cooldown: strain shown"    "Strain: thermal or performance throttling"  FAKE_RUNNING= FAKE_HOT=1
cool "cooldown: list with PIDs"  "Running:
1. iOS Simulator (group ios): PIDs 101 103
2. Gradle daemon (group android): PIDs 102
3. Metro/Expo dev server (group -): PIDs 104"            FAKE_RUNNING="$sim
$gradle
$sim
$metro"
cool "cooldown: build marked"    "1. xcodebuild (group ios, build in progress): PIDs 101"  FAKE_RUNNING="$xcb"

# Hogs by CPU (fake ps: pid ppid uid %cpu rss-KB args): grouped by name and owner, top 5 at 25% or more,
# numbered after the pattern list; system, other users' and Claude's entries unnumbered; pattern matches
# (fake pgrep: PID 101) and their children left out.
me="$(id -u)"
hogs="1 0 0 0.0 1000 /sbin/launchd
414 1 88 40.0 86000 /System/Library/PrivateFrameworks/SkyLight.framework/Resources/WindowServer -daemon
500 1 $me 30.0 300000 /Applications/Claude.app/Contents/MacOS/Claude
501 500 $me 20.0 200000 /Users/x/Library/Application Support/Claude/claude-code/2.1/claude.app/Contents/MacOS/claude --verbose
600 1 $me 60.0 400000 node /app/node_modules/.bin/indexer.js --watch
601 600 $me 30.0 100000 node /app/worker.js
700 1 $me 10.0 1000 /usr/local/bin/mytool
800 1 $me 45.0 2097152 /Applications/Google Chrome.app/Contents/MacOS/Google Chrome
801 800 $me 20.0 1048576 /Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Helper.app/Contents/MacOS/Google Chrome Helper --type=renderer
900 1 0 55.0 1000 /usr/local/bin/rootthing
950 1 $me 26.0 1000 /opt/x/sixth
101 1 $me 80.0 500000 $gradle
102 101 $me 30.0 1000 /usr/bin/java worker"
cool "cooldown: hogs by CPU"     "Running:
1. Gradle daemon (group android): PIDs 101
Busy now (not in patterns.conf, 25% CPU or more; - means do not stop):
2. node indexer.js: 90% CPU, 488 MB, PID 600 (2 processes)
3. Google Chrome (app, may hold unsaved work): 65% CPU, 3.0 GB, PID 800 (2 processes)
- rootthing (system, do not stop): 55% CPU, 0 MB, PID 900
- Claude (Claude itself, do not stop): 50% CPU, 488 MB, PID 500 (2 processes)
- WindowServer (system, do not stop): 40% CPU, 83 MB, PID 414"   FAKE_RUNNING="$gradle" FAKE_PS="$hogs"
out="$(FAKE_RUNNING="$gradle" FAKE_PS="$hogs" "$root/skills/cooldown/status.sh" 2>&1)"
case "$out" in *mytool* | *sixth* | *worker* | *GradleDaemon*) echo "FAIL cooldown: under threshold, 6th or pattern match listed: $out"; fail=1 ;;
  *) echo "ok   cooldown: no hog under 25%, past top 5 or matching a pattern" ;; esac
cool "cooldown: Claude Code on node"  "- node cli.js (Claude itself, do not stop): 30% CPU"  FAKE_RUNNING= \
  FAKE_PS="7 1 $me 30.0 1000 node /usr/local/lib/node_modules/@anthropic-ai/claude-code/cli.js"
cool "cooldown: no hogs"         "Running: nothing heavy
Busy now: nothing else at 25% CPU or more"                  FAKE_RUNNING= FAKE_PS="700 1 $me 24.0 1000 /usr/local/bin/mytool"
# The leftover report stays name-only: an unlisted hog never makes it speak, turn after turn.
FAKE_PS="$hogs" stop "leftovers: unlisted hog not reported"     "" s6 ""
FAKE_PS="$hogs" stop "leftovers: unlisted hog, next turn quiet"  "" s6 ""

# Mode slow (the default) and rules in the ask hook. Slow ignores other running groups; under strain it asks
# and leaves a .strong file so an allowed command runs in background mode. Rules never acts.
mode() { # name, expected (ask|silent), mode, command, FAKE_RUNNING, FAKE_HOT
  local out got=silent
  out="$(printf '{"session_id":"m1","tool_input":{"command":"%s"}}' "$4" |
    CLAUDE_PLUGIN_OPTION_MODE="$3" FAKE_RUNNING="$5" FAKE_HOT="$6" "$root/hooks/heavy-check.sh")"
  case "$out" in *'"permissionDecision":"ask"'*) got=ask ;; esac
  if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: expected $2, got $got: $out"; fail=1; fi
}
strong="$CLAUDE_PLUGIN_DATA/throttle-m1.strong"
# The plugin loaded mid-session (no .started), or a route reported broken: the ask promises no background mode.
bgask() { printf '{"session_id":"m1","tool_input":{"command":"npm test"}}' | CLAUDE_PLUGIN_OPTION_MODE=slow FAKE_HOT=1 "$root/hooks/heavy-check.sh"; }
nobg() { # name
  local out
  out="$(bgask)"
  case "$out" in *"background mode"*) echo "FAIL $1: $out"; fail=1 ;;
    *'"permissionDecision":"ask"'*) [ ! -e "$strong" ] && echo "ok   $1" || { echo "FAIL $1: .strong written"; fail=1; } ;;
    *) echo "FAIL $1: no ask: $out"; fail=1 ;; esac
}
mkdir -p "$CLAUDE_PLUGIN_DATA"
nobg "slow: loaded mid-session, no background mode"
: >"${strong%.strong}.started" && : >"${strong%.strong}.told"
nobg "slow: broken route, no background mode"
rm -f "${strong%.strong}.told"
case "$(bgask)" in *"it runs in background mode"*) echo "ok   slow: route set up, background mode" ;; *) echo "FAIL slow: no background mode with .started"; fail=1 ;; esac
mode "slow: other group running, no ask"  silent slow  "npx expo run:ios"  "$emu" ""
[ ! -e "$strong" ] && echo "ok   slow: no strain, no .strong" || { echo "FAIL slow: .strong without strain"; fail=1; }
mode "slow: strain asks"                  ask    slow  "npx expo run:ios"  ""     1
[ -e "$strong" ] && echo "ok   slow: strain leaves .strong" || { echo "FAIL slow: no .strong under strain"; fail=1; }
mode "slow: light command under strain"   silent slow  "ls"                ""     1
[ -e "$strong" ] && echo "ok   slow: light command keeps .strong" || { echo "FAIL slow: light command dropped .strong"; fail=1; }
mode "slow: strain gone"                  silent slow  "npx expo run:ios"  ""     ""
[ ! -e "$strong" ] && echo "ok   slow: .strong removed" || { echo "FAIL slow: .strong left"; fail=1; }
mode "unknown mode is slow"               silent fast  "npx expo run:ios"  "$emu" ""
mode "rules: never asks"                  silent rules "npx expo run:ios"  "$emu" 1

# Mode slow: ask when a `job` of any group is busy (its processes and their children at 25% CPU or more).
watch="node /app/node_modules/.bin/vitest --watch"
FAKE_PS="101 1 80.0 $jest"  mode "slow: busy test run, own group asks"     ask    slow "npm test"         "" ""
FAKE_PS="101 1 80.0 $jest"  mode "slow: busy test run, build asks"         ask    slow "npm run build"    "" ""
FAKE_PS="101 1 80.0 $jest"  mode "slow: busy test run, ios build asks"     ask    slow "npx expo run:ios" "" ""
FAKE_PS="101 1 0.3 $watch"  mode "slow: idle watcher, no ask"              silent slow "npm test"         "" ""
FAKE_PS="101 1 0.2 $watch
300 101 12.0 node worker.js
301 300 50.0 node worker.js" mode "slow: busy grandchild of a watcher asks" ask    slow "npm test"         "" ""
FAKE_PS="101 1 0.2 $watch
300 1 99.0 node other.js"   mode "slow: busy process outside the tree"     silent slow "npm test"         "" ""
FAKE_PS="101 1 15.0 $watch
102 1 15.0 $watch"          mode "slow: two runs add up"                   ask    slow "npm test"         "" ""
FAKE_PS="101 1 99.0 $vite"  mode "slow: busy dev server is not a job"      silent slow "npm test"         "" ""
FAKE_PS="300 1 99.0 node x" mode "slow: nothing heavy running"             silent slow "npm test"         "" ""
FAKE_PS="101 1 80.0 $jest"  mode "slow: light command, busy job"           silent slow "ls"               "" ""
FAKE_PS="101 1 80.0 $jest"  mode "rules: busy job, no ask"                 silent rules "npm test"        "" ""
FAKE_PS="101 1 80.0 $jest" CLAUDE_PLUGIN_OPTION_ASK_WHEN_BUSY=false mode "slow: ask_when_busy off" silent slow "npm test" "" ""
FAKE_PS="101 1 80.0 $jest" CLAUDE_PLUGIN_OPTION_ASK_WHEN_BUSY=false mode "slow: ask_when_busy off, strain asks" ask slow "npm test" "" 1
CLAUDE_PLUGIN_OPTION_ASK_WHEN_BUSY=false mode "ask: ask_when_busy off"  silent ask  "npx expo run:ios" "$emu" ""
mode "ask: idle watcher still asks (0.2.0)"                          ask    ask  "npm test"         "$watch" ""
out="$(printf '{"tool_input":{"command":"npm test"}}' | FAKE_PS="101 1 80.0 $jest" CLAUDE_PLUGIN_OPTION_MODE=slow "$root/hooks/heavy-check.sh")"
case "$out" in *"already running: Test runner. Wait for it to finish, or allow this to run both."*) echo "ok   slow: busy reason names the job" ;; *) echo "FAIL slow busy reason: $out"; fail=1 ;; esac
# Busy and under strain: one reason, both causes, the prefix once (modes slow and ask).
for m in slow ask; do
  out="$(printf '{"tool_input":{"command":"npm test"}}' | FAKE_PS="101 1 80.0 $jest" FAKE_RUNNING="$jest" FAKE_HOT=1 CLAUDE_PLUGIN_OPTION_MODE=$m "$root/hooks/heavy-check.sh")"
  case "$out" in *"dont-fry-my-pc: already running: Test runner. "*" The machine is under strain (thermal or performance throttling). Consider waiting before this test command."*)
    if [ "$(printf '%s' "$out" | grep -o 'dont-fry-my-pc:' | wc -l | tr -d ' ')" = 1 ]; then echo "ok   $m: busy and strain, prefix once"; else echo "FAIL $m: prefix repeated: $out"; fail=1; fi ;;
    *) echo "FAIL $m busy and strain reason: $out"; fail=1 ;; esac
done

# Subagent hook: asks under strain in modes slow and ask, silent otherwise.
agent() { # name, expected (ask|silent), mode, FAKE_HOT
  local out got=silent
  out="$(printf '{"tool_name":"Agent","tool_input":{"prompt":"x"}}' | CLAUDE_PLUGIN_OPTION_MODE="$3" FAKE_HOT="$4" "$root/hooks/agent-check.sh" 2>&1)"
  case "$out" in *'"permissionDecision":"ask"'*'under strain (thermal or performance throttling)'*) got=ask ;; esac
  if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: expected $2, got $got: $out"; fail=1; fi
}
agent "agent: slow, strain asks"     ask    slow  1
agent "agent: slow, no strain"       silent slow  ""
agent "agent: ask, strain asks"      ask    ask   1
agent "agent: ask, no strain"        silent ask   ""
agent "agent: rules, strain"         silent rules 1

# throttle.sh: the env file line at session start, and telling the user once when the route is broken.
envf="$stub/envfile" st="$CLAUDE_PLUGIN_DATA/throttle-t1"
thr() { printf '{"session_id":"%s"}' "${2:-t1}" | CLAUDE_PLUGIN_OPTION_MODE=slow "$root/hooks/throttle.sh" "$1" 2>&1; }
out="$(CLAUDE_ENV_FILE="$envf" thr start; CLAUDE_ENV_FILE="$envf" thr start)"
[ -z "$out" ] && [ "$(grep -c 'clamp.sh' "$envf")" = 1 ] && echo "ok   throttle: one env file line" || { echo "FAIL throttle start: $out: $(cat "$envf")"; fail=1; }
out="$(printf '{"session_id":"t2"}' | CLAUDE_ENV_FILE="$stub/envfile-ask" CLAUDE_PLUGIN_OPTION_MODE=ask "$root/hooks/throttle.sh" start)"
[ -z "$out" ] && ! grep -q clamp.sh "$stub/envfile-ask" && echo "ok   throttle: mode ask writes no clamp line" || { echo "FAIL throttle ask: $out"; fail=1; }
out="$(unset CLAUDE_ENV_FILE; thr start t3; thr check t3)"
case "$out" in *'"systemMessage":"dont-fry-my-pc: Claude Code gave the plugin no env file, so heavy commands run at normal priority.'*'}') echo "ok   throttle: no env file, told once" ;; *) echo "FAIL throttle no env file: $out"; fail=1 ;; esac
[ "$(printf '%s\n' "$out" | grep -c systemMessage)" = 1 ] || { echo "FAIL throttle told twice: $out"; fail=1; }
out="$(thr check)"
case "$out" in *'low priority is not being applied'*) echo "ok   throttle: no .ok, told" ;; *) echo "FAIL throttle check: $out"; fail=1 ;; esac
rm -f "$st.told"
out="$(thr check t4; thr check t4)"
case "$out" in *'loaded after this session started'*systemMessage*) echo "FAIL throttle mid-session told twice: $out"; fail=1 ;;
  *'loaded after this session started'*'Start a new session'*) echo "ok   throttle: loaded mid-session, told once" ;; *) echo "FAIL throttle mid-session: $out"; fail=1 ;; esac

# Worker caps (core_budget): N from the core count, the env file line, and the rule line for flag-only tools.
for c in "1 half 1" "2 half 1" "4 half 2" "8 half 4" "10 half 5" "1 quarter 1" "4 quarter 1" "8 quarter 2" "10 quarter 2" \
  "8 all -" "8 junk 4" "x half -" "- half -"; do
  set -- $c
  got="$(export FAKE_CORES="${1#-}" CLAUDE_PLUGIN_OPTION_CORE_BUDGET="$2"; here="$root/hooks"; . "$root/hooks/lib.sh"; budget)"
  [ "${got:--}" = "$3" ] && echo "ok   budget: $1 cores, $2: ${3}" || { echo "FAIL budget $1 cores $2: got '$got', want $3"; fail=1; }
done
caps() { # name, env file, then env assignments for throttle.sh start (run twice: resume, clear, compact)
  local f="$2"; shift 2; rm -f "$f"
  printf '{"session_id":"c1"}' | env CLAUDE_ENV_FILE="$f" "$@" "$root/hooks/throttle.sh" start >/dev/null
  printf '{"session_id":"c1"}' | env CLAUDE_ENV_FILE="$f" "$@" "$root/hooks/throttle.sh" start >/dev/null
  grep -c CARGO_BUILD_JOBS "$f" 2>/dev/null || echo 0
}
cf="$stub/envfile-caps"
[ "$(caps slow "$cf" CLAUDE_PLUGIN_OPTION_MODE=slow)" = 1 ] && [ "$(grep -c clamp.sh "$cf")" = 1 ] && echo "ok   caps: slow, one line after two starts" || { echo "FAIL caps slow: $(cat "$cf")"; fail=1; }
[ "$(caps ask "$cf" CLAUDE_PLUGIN_OPTION_MODE=ask)" = 1 ] && echo "ok   caps: ask exports" || { echo "FAIL caps ask: $(cat "$cf")"; fail=1; }
[ "$(caps rules "$cf" CLAUDE_PLUGIN_OPTION_MODE=rules)" = 0 ] && echo "ok   caps: rules exports nothing" || { echo "FAIL caps rules: $(cat "$cf")"; fail=1; }
[ "$(caps all "$cf" CLAUDE_PLUGIN_OPTION_MODE=ask CLAUDE_PLUGIN_OPTION_CORE_BUDGET=all)" = 0 ] && echo "ok   caps: all exports nothing" || { echo "FAIL caps all: $(cat "$cf")"; fail=1; }
caps x "$cf" CLAUDE_PLUGIN_OPTION_MODE=ask >/dev/null
for sh in "$(command -v bash)" "$(command -v zsh)"; do
  [ -n "$sh" ] || continue
  out="$(env -u CARGO_BUILD_JOBS -u RUST_TEST_THREADS -u GOFLAGS -u PYTEST_XDIST_AUTO_NUM_WORKERS -u TURBO_CONCURRENCY \
    "$sh" -uc "$(cat "$cf")"'
echo "$CARGO_BUILD_JOBS $RUST_TEST_THREADS ${GOFLAGS-unset} $PYTEST_XDIST_AUTO_NUM_WORKERS $TURBO_CONCURRENCY"; env | grep -c "^CARGO_BUILD_JOBS="' 2>&1)"
  [ "$out" = "4 4 unset 4 4
1" ] && echo "ok   caps: exported in $sh" || { echo "FAIL caps exported ($sh): $out"; fail=1; }
  out="$(CARGO_BUILD_JOBS=7 TURBO_CONCURRENCY=1 "$sh" -c "$(cat "$cf")"'
echo "$CARGO_BUILD_JOBS $TURBO_CONCURRENCY"' 2>&1)"
  [ "$out" = "7 1" ] && echo "ok   caps: user values kept ($sh)" || { echo "FAIL caps user values ($sh): $out"; fail=1; }
done
# Never above a tool default: cargo, Rust tests and xdist default to the core count, turbo to 10.
for c in 1 2 3 8 18 20 64; do
  n="$(FAKE_CORES=$c; export FAKE_CORES; here="$root/hooks"; . "$root/hooks/lib.sh"; budget)"
  FAKE_CORES=$c caps "$c cores" "$cf" CLAUDE_PLUGIN_OPTION_MODE=ask >/dev/null
  t=0; grep -q TURBO_CONCURRENCY "$cf" && t=1
  [ "$n" -le "$c" ] && { [ "$n" -lt 10 ] && [ $t = 1 ] || { [ "$n" -ge 10 ] && [ $t = 0 ]; }; } &&
    echo "ok   caps: $c cores, N=$n, turbo $t" || { echo "FAIL caps default $c cores: N=$n turbo $t"; fail=1; }
done
out="$("$root/hooks/rules.sh")"
case "$out" in *'- Worker cap on this machine is 4. Pass it yourself: jest and vitest `--maxWorkers=4`, Gradle `--max-workers=4`, `go build` and `go test` `-p 4`, xcodebuild `-jobs 4` and `-maximum-parallel-testing-workers 4`.') echo "ok   rules: worker cap line" ;; *) echo "FAIL rules: worker cap line: $out"; fail=1 ;; esac
out="$(CLAUDE_PLUGIN_OPTION_CORE_BUDGET=all "$root/hooks/rules.sh")"
case "$out" in *'Worker cap'*) echo "FAIL rules: cap line with all"; fail=1 ;; *) echo "ok   rules: no cap line with all" ;; esac

# clamp.sh and clamp-run.sh in a real shell, the way Claude Code runs a Bash command: the env file text, then
# eval '<command>' < /dev/null && pwd -P >| <cwd file>. Fake taskpolicy, chrt and nice log and run the rest.
printf '%s\n' '#!/bin/sh' 't="${0##*/}"' \
  'if [ "$t" = taskpolicy ] && [ "$1" = -b ]; then a="$1"; shift; else a="$1 $2"; shift 2; fi' \
  '[ -n "$FAKE_FAIL" ] && exit 1' '[ "$3" = : ] || echo "$t $a" >>"$FAKE_LOG"' 'exec "$@"' >"$stub/fake"
printf '#!/bin/sh\necho "cargo $*"\n' >"$stub/cargo"
chmod +x "$stub/fake" "$stub/cargo"
kit() { # name, tools: a PATH folder holding only these fakes and awk, cat, tr, rm, cargo
  local d="$stub/kit-$1" t
  mkdir -p "$d" && ln -s "$(command -v awk)" "$(command -v cat)" "$(command -v tr)" "$(command -v rm)" "$stub/cargo" "$d/"
  shift
  for t; do ln -s "$stub/fake" "$d/$t"; done
}
kit mac taskpolicy && kit linux chrt nice && kit nice nice && kit none
mkdir -p "$stub/work/sub"
clamp() { # name, shell, kit, command, expected log ("" = not clamped, "*" = any), expected output, expected exit code
  local log="$stub/log" cwdf="$stub/cwd" out code err q got
  rm -f "$log" "$cwdf"
  q="$(printf '%s' "$4" | sed "s/'/'\"'\"'/g")"
  out="$(cd "$stub/work" && PATH="$stub/kit-$3" FAKE_LOG="$log" "$2" -c "true && $(cat "$envf")
: && eval '$q' < /dev/null && pwd -P >| $cwdf" 2>"$stub/err")"
  code=$?
  err="$(cat "$stub/err")"
  got="$(cat "$log" 2>/dev/null)"
  if [ -n "$err" ]; then echo "FAIL $1 ($2): stderr: $err"; fail=1
  elif [ "$5" != "*" ] && [ "$got" != "$5" ]; then echo "FAIL $1 ($2): expected '${5:-not clamped}', got '$got'"; fail=1
  elif [ "$out" != "$6" ] || [ "$code" != "${7:-0}" ]; then echo "FAIL $1 ($2): output '$out' exit $code"; fail=1
  else echo "ok   $1 ($2)"; fi
}
for sh in "$(command -v bash)" "$(command -v zsh)"; do
  [ -n "$sh" ] || continue # zsh only where installed
  clamp "light command untouched"       "$sh" mac   "echo hi"                                "" "hi"
  clamp "heavy: utility"                "$sh" mac   "cargo build"                            "taskpolicy -c utility" "cargo build"
  clamp "exit code kept"                "$sh" mac   "cargo build; exit 7"                    "taskpolicy -c utility" "cargo build" 7
  clamp "cd then heavy"                 "$sh" mac   "cd sub && cargo build"                  "taskpolicy -c utility" "cargo build"
  [ "$(cat "$stub/cwd")" = "$(cd "$stub/work/sub" && pwd -P)" ] && echo "ok   cd then heavy: working directory kept ($sh)" || { echo "FAIL cd then heavy ($sh): cwd $(cat "$stub/cwd")"; fail=1; }
  clamp "quotes and pipe"               "$sh" mac   "cargo build --features 'a b' | cat"     "taskpolicy -c utility" "cargo build --features a b"
  clamp "env assignment"                "$sh" mac   "CI=1 cargo test"                        "taskpolicy -c utility" "cargo test"
  clamp "subshell"                      "$sh" mac   "(cargo check)"                          "taskpolicy -c utility" "cargo check"
  clamp "background run"                "$sh" mac   "cargo run & wait"                       "taskpolicy -c utility" "cargo run"
  clamp "heredoc"                       "$sh" mac   "cat <<'X'
cargo build
X"                                                                                           "*" "cargo build"
  clamp "echo mentioning heavy"         "$sh" mac   "echo cargo build"                       "" "cargo build"
  clamp "git message mentioning heavy"  "$sh" mac   "git commit -m 'cargo build' 2>/dev/null; echo done" "" "done"
  # .strong holds the command the strain ask was about: only that command runs in background mode, once.
  printf '{"session_id":"t1","tool_input":{"command":"cargo build"}}' |
    CLAUDE_PLUGIN_OPTION_MODE=slow FAKE_HOT=1 "$root/hooks/heavy-check.sh" >/dev/null
  clamp "under strain: echo keeps marker" "$sh" mac "echo hi"                                "" "hi"
  clamp "under strain: allowed runs in background" "$sh" mac "cargo build"                   "taskpolicy -b" "cargo build"
  [ ! -e "$st.strong" ] && echo "ok   under strain: marker gone after use ($sh)" || { echo "FAIL under strain: marker left ($sh)"; fail=1; }
  clamp "after use: utility again"      "$sh" mac   "cargo build"                            "taskpolicy -c utility" "cargo build"
  printf 'cargo build' >"$st.strong" # the user answered No: the marker stays
  clamp "after a No: other command utility" "$sh" mac "cargo test"                          "taskpolicy -c utility" "cargo test"
  [ ! -e "$st.strong" ] && echo "ok   after a No: stale marker removed ($sh)" || { echo "FAIL after a No: marker left ($sh)"; fail=1; }
  printf "%s" "cargo build --features 'a b'" >"$st.strong"
  clamp "under strain: quoted command"  "$sh" mac   "cargo build --features 'a b' | cat"     "taskpolicy -b" "cargo build --features a b"
  clamp "Linux: chrt"                   "$sh" linux "cargo build"                            "chrt -i 0" "cargo build"
  clamp "no chrt: nice"                 "$sh" nice  "cargo build"                            "nice -n 19" "cargo build"
  clamp "no tool: unchanged"            "$sh" none  "cargo build; exit 3"                    "" "cargo build" 3
  FAKE_FAIL=1 clamp "tool fails: unchanged" "$sh" mac "cargo build"                          "" "cargo build"
done
[ -e "$st.ok" ] && echo "ok   clamp: .ok written" || { echo "FAIL clamp: no .ok"; fail=1; }
out="$(printf '{"session_id":"t1"}' | CLAUDE_PLUGIN_OPTION_MODE=slow "$root/hooks/throttle.sh" check)"
[ -z "$out" ] && echo "ok   throttle: .ok, silent" || { echo "FAIL throttle check with .ok: $out"; fail=1; }
# No execution string (a script, not -c): nothing done. Plugin gone mid-session: the command still runs.
rm -f "$st.ok"
printf '%s\ncargo build\n' "$(cat "$envf")" >"$stub/script.sh"
out="$(PATH="$stub/kit-mac" FAKE_LOG="$stub/log" "$BASH" "$stub/script.sh" 2>&1)"
[ "$out" = "cargo build" ] && [ ! -e "$st.ok" ] && echo "ok   no execution string: untouched" || { echo "FAIL no execution string: $out"; fail=1; }
sed "s|$root/hooks|$stub/gone|g" "$envf" >"$stub/envfile-gone"
out="$(PATH="$stub/kit-mac" FAKE_LOG="$stub/log" "$BASH" -c "$(cat "$stub/envfile-gone")
cargo build" 2>&1)"
[ "$out" = "cargo build" ] && echo "ok   plugin gone: command runs" || { echo "FAIL plugin gone: $out"; fail=1; }

exit $fail

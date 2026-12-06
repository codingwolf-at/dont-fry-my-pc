# Shared checks for dont-fry-my-pc hooks. Each list function prints one line per running thing, nothing when idle.
# pgrep only: cheap, and never starts a service (simctl would wake CoreSimulator).

has() { pgrep "$@" >/dev/null 2>&1; }

ios_heavy() {
  has -x launchd_sim && echo "iOS Simulator"
  has -x xcodebuild && echo "xcodebuild"
}

android_heavy() {
  has -f qemu-system && echo "Android emulator"
  has -f GradleDaemon && echo "Gradle daemon"
  has -f KotlinCompileDaemon && echo "Kotlin daemon"
}

dev_servers() {
  has -f '(expo|react-native)[^ ]* start' && echo "Metro/Expo dev server"
}

# macOS only; where pmset is missing the machine never counts as hot.
is_hot() {
  local t
  t="$(pmset -g therm 2>/dev/null)" || return 1
  echo "$t" | grep -Eq 'CPU_Speed_Limit[[:space:]]*=[[:space:]]*[0-9]{1,2}$' && return 0
  echo "$t" | grep -i 'warning level' | grep -viq 'no .*warning level has been recorded'
}

# "a\nb" -> "a, b"
join() { paste -sd, - | sed 's/,/, /g'; }

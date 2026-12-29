#!/bin/bash
# Builds Steam Shell and puts it into /Applications.
#   update.sh app     build, install and open
#   update.sh test    run the tests
#   update.sh sample  build and open with made-up games, without touching the installed app
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
BUILD="$HERE/../DerivedData"

if [ -d /Applications/Xcode.app ]; then
  export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
fi

# only for the processor of this Mac: a build for Intel too would take twice as long
run() { xcodebuild -quiet -project "$HERE/SteamShell.xcodeproj" -scheme SteamShell -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath "$BUILD" "$@"; }

case "${1:-app}" in
app)
  echo "Building..."
  run -configuration Release build
  # the old one has to be gone first, or macOS refuses to open the new one (error -600)
  if pgrep -x SteamShell >/dev/null; then
    osascript -e 'quit app id "com.mohinska.steamshell"' >/dev/null 2>&1 || true
    for _ in $(seq 50); do
      pgrep -x SteamShell >/dev/null || break
      sleep 0.2
    done
  fi
  ditto "$BUILD/Build/Products/Release/SteamShell.app" /Applications/SteamShell.app
  open /Applications/SteamShell.app || { sleep 2 && open /Applications/SteamShell.app; }
  echo "Done: /Applications/SteamShell.app"
  ;;
test)
  run test
  echo "All tests passed"
  ;;
sample)
  run -configuration Debug build
  open -n "$BUILD/Build/Products/Debug/SteamShell.app" --args -sample-data
  ;;
*)
  sed -n '2,5s/^# \{0,1\}//p' "$0"
  exit 1
  ;;
esac

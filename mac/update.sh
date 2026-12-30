#!/bin/bash
# Builds Steam Shell and puts it into /Applications.
#   update.sh app     build, install and open
#   update.sh test    run the tests
#   update.sh sample  build and open with made-up games, without touching the installed app
#   update.sh build   only build, as GitHub does for a release
#   update.sh key     once: make the key that signs the updates and give it to GitHub
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
BUILD="$HERE/../DerivedData"

if [ -d /Applications/Xcode.app ]; then
  export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
fi

# the number of commits is the number of the build: an update is a build with a bigger one
NUMBER="$(git -C "$HERE" rev-list --count HEAD 2>/dev/null || echo 1)"

# only for the processor of this Mac: a build for Intel too would take twice as long
run() { xcodebuild -quiet -project "$HERE/SteamShell.xcodeproj" -scheme SteamShell -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath "$BUILD" CURRENT_PROJECT_VERSION="$NUMBER" "$@"; }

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
build)
  run -configuration Release build
  ;;
key)
  command -v gh >/dev/null || { echo "Install the GitHub CLI first: brew install gh"; exit 1; }
  gh auth status >/dev/null 2>&1 || { echo "Sign in first: gh auth login"; exit 1; }
  run -resolvePackageDependencies
  tool="$BUILD/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys"
  "$tool" --account steamshell >/dev/null # stays in the Keychain; an existing one is kept
  plutil -replace SUPublicEDKey -string "$("$tool" --account steamshell -p)" "$HERE/Info.plist"
  secret="$(mktemp -d)"
  trap 'rm -rf "$secret"' EXIT
  "$tool" --account steamshell -x "$secret/key" >/dev/null
  gh secret set SPARKLE_KEY -R mohinska/steam-shell <"$secret/key"
  echo "Done. Commit mac/Info.plist and push."
  ;;
*)
  sed -n '2,7s/^# \{0,1\}//p' "$0"
  exit 1
  ;;
esac

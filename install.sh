#!/bin/sh
# Install or update this yabai fork on macOS:
#   curl -fsSL https://raw.githubusercontent.com/SichangHe/yabai/fast/install.sh | sh
set -eu

[ "$(uname -s)" = Darwin ] || { echo "macOS only" >&2; exit 1; }

BIN=/usr/local/bin/yabai
URL=https://github.com/SichangHe/yabai/releases/latest/download/yabai.tar.gz
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo "downloading $URL"
curl -fsSL "$URL" -o "$TMP/yabai.tar.gz"
tar -xzf "$TMP/yabai.tar.gz" -C "$TMP"
NEW="$TMP/archive/bin/yabai"
xattr -c "$NEW" 2>/dev/null || true

# stop the running service (old and new launchd labels)
for label in com.koekeishiya.yabai com.asmvik.yabai; do
    plist="$HOME/Library/LaunchAgents/$label.plist"
    if [ -f "$plist" ]; then
        launchctl bootout "gui/$(id -u)" "$plist" 2>/dev/null || true
        rm -f "$plist"
    fi
done

SUDO=""
[ -w "$(dirname "$BIN")" ] || SUDO=sudo
$SUDO mkdir -p "$(dirname "$BIN")"
# remove before copying: overwriting a binary in place makes macOS kill it
$SUDO rm -f "$BIN"
$SUDO cp "$NEW" "$BIN"
$SUDO codesign -fs - "$BIN"

# passwordless `sudo yabai --load-sa`, pinned to this binary's hash
HASH=$(shasum -a 256 "$BIN" | cut -d' ' -f1)
RULE="$(whoami) ALL=(root) NOPASSWD: sha256:$HASH $BIN --load-sa"
printf '%s\n' "$RULE" > "$TMP/yabai.sudoers"
sudo visudo -cf "$TMP/yabai.sudoers" >/dev/null
sudo install -m 0440 -o root -g wheel "$TMP/yabai.sudoers" /private/etc/sudoers.d/yabai

"$BIN" --install-service
"$BIN" --start-service
sudo "$BIN" --load-sa || true

echo "installed $("$BIN" --version)"
echo "if yabai does not start: System Settings > Privacy & Security > Accessibility,"
echo "remove yabai, add $BIN, then run: yabai --restart-service"
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility" 2>/dev/null || true

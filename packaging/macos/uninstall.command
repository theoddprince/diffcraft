#!/usr/bin/env bash
# Uninstall DiffCraft from this Mac. Double-click it in Finder, or run it in Terminal.
# Removes DiffCraft.app (from /Applications or ~/Applications), a diffcraft-cli link in
# /usr/local/bin or /opt/homebrew/bin that points into the app, and, if you agree, your settings.
set -u

echo "DiffCraft uninstaller"
echo

found=0
for app in "/Applications/DiffCraft.app" "$HOME/Applications/DiffCraft.app"; do
    [ -d "$app" ] || continue
    found=1
    if [ -w "$(dirname "$app")" ]; then
        rm -rf "$app"
    else
        echo "Removing $app needs an administrator password."
        sudo rm -rf "$app"
    fi
    if [ -d "$app" ]; then
        echo "Could not remove $app"
    else
        echo "Removed $app"
    fi
done
[ "$found" -eq 1 ] || echo "DiffCraft.app is not in /Applications or ~/Applications."

for link in /usr/local/bin/diffcraft-cli /usr/local/bin/diffcraft /opt/homebrew/bin/diffcraft-cli /opt/homebrew/bin/diffcraft; do
    if [ -L "$link" ] && readlink "$link" | grep -q "DiffCraft.app"; then
        rm -f "$link" 2>/dev/null || sudo rm -f "$link"
        echo "Removed $link"
    fi
done

echo
read -r -p "Also delete your DiffCraft settings and saved sessions? [y/N] " answer
case "$answer" in
    [yY]*)
        rm -rf "$HOME/Library/Application Support/io.github.theoddprince.DiffCraft" \
               "$HOME/Library/Application Support/DiffCraft" \
               "$HOME/Library/Saved Application State/io.github.theoddprince.diffcraft.savedState" \
               "$HOME/Library/Preferences/io.github.theoddprince.diffcraft.plist"
        echo "Settings deleted."
        ;;
    *) echo "Settings kept." ;;
esac

echo
echo "DiffCraft has been uninstalled. You can close this window."

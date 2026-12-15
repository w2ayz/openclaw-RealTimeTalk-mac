#!/bin/bash
# Enable / disable the RTT floating widget as a login LaunchAgent.
#   status   prints "on" or "off"  (on = loaded in launchd now)
#   enable   build if needed, install plist, un-disable, load  -> starts now + at every login
#   disable  unload now AND mark disabled so it stays off across reboots
# Bash 3.2 safe (macOS system bash).
set -u
DIR="$(cd "$(dirname "$0")" && pwd)"
LABEL=ai.openclaw.rttwidget
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
APP="$DIR/RTTWidget.app"
BIN="$APP/Contents/MacOS/RTTWidget"
DOM="gui/$(id -u)"

loaded() { launchctl print "$DOM/$LABEL" >/dev/null 2>&1; }

case "${1:-status}" in
    status)
        if loaded; then echo on; else echo off; fi
        ;;
    enable)
        if [ ! -x "$BIN" ] || [ "$DIR/RTTWidget.swift" -nt "$BIN" ]; then
            "$DIR/build.sh" >&2 || { echo "build failed" >&2; exit 1; }
        fi
        mkdir -p "$HOME/Library/LaunchAgents" /tmp/openclaw
        cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$LABEL</string>
<key>ProgramArguments</key><array><string>$BIN</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
<key>LimitLoadToSessionType</key><string>Aqua</string>
<key>ProcessType</key><string>Interactive</string>
<key>StandardErrorPath</key><string>/tmp/openclaw/rttwidget.log</string>
<key>StandardOutPath</key><string>/tmp/openclaw/rttwidget.log</string>
</dict></plist>
PL
        launchctl enable "$DOM/$LABEL" 2>/dev/null || true
        if ! loaded; then
            pkill -x RTTWidget 2>/dev/null || true   # a hand-launched copy would double up
            sleep 1
            for _ in 1 2 3; do
                launchctl bootstrap "$DOM" "$PLIST" 2>/dev/null && break
                sleep 1
            done
        fi
        loaded && echo on || { echo "bootstrap failed" >&2; exit 1; }
        ;;
    disable)
        launchctl bootout "$DOM/$LABEL" 2>/dev/null || true
        launchctl disable "$DOM/$LABEL" 2>/dev/null || true
        pkill -x RTTWidget 2>/dev/null || true
        echo off
        ;;
    *)
        echo "usage: $0 status|enable|disable" >&2; exit 2
        ;;
esac

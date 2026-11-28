#!/bin/sh
set -eu
project_root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cd "$project_root"
if [ "${1:-}" = client ]; then
	dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.GetId > /dev/null
	XPWM_LOGON_AUTO=1 XPWM_SOUND_MUTE=1 XPWM_SESSION_DRY_RUN=1 XPWM_SESSION_MARKER="$XDG_RUNTIME_DIR/logon" \
		GDK_BACKEND=wayland ./shell/xpwm-logon
	test -s "$XDG_RUNTIME_DIR/logon"
	XPWM_LOGOFF_DELAY_MS=80 XPWM_SOUND_MUTE=1 XPWM_SESSION_DRY_RUN=1 XPWM_SESSION_MARKER="$XDG_RUNTIME_DIR/logoff" \
		GDK_BACKEND=wayland ./shell/xpwm-logoff
	test "$(cat "$XDG_RUNTIME_DIR/logoff")" = logoff
	XPWM_LOGOFF_DELAY_MS=80 XPWM_SOUND_MUTE=1 XPWM_SESSION_MARKER="$XDG_RUNTIME_DIR/preview" \
  GDK_BACKEND=wayland ./shell/xpwm-logoff --preview
 test "$(cat "$XDG_RUNTIME_DIR/preview")" = logoff
	test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
	XPWM_COMPOSITOR_PID=$$ XPWM_LOGOFF_DELAY_MS=80 XPWM_SOUND_MUTE=1 GDK_BACKEND=wayland \
		./shell/xpwm-logoff 2>"$XDG_RUNTIME_DIR/invalid-logoff"
	grep -q 'Unable to identify the XPWm session' "$XDG_RUNTIME_DIR/invalid-logoff"
	printf '%s\n' 'PASS: XP logon and preview screens, foreign PID rejected'
	export XPWM_LOGOFF_DELAY_MS=80 XPWM_SOUND_MUTE=1 GDK_BACKEND=wayland
	exec ./shell/xpwm-logoff
fi
test_runtime=$(mktemp -d /tmp/xpwm-session-screen.XXXXXX)
trap 'rm -rf -- "$test_runtime"' EXIT HUP INT TERM
export XDG_RUNTIME_DIR="$test_runtime"
export WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman
unset WAYLAND_DISPLAY DISPLAY
XPWM_SESSION_BUS=1 DBUS_SESSION_BUS_ADDRESS="unix:path=$test_runtime/parent-bus" \
	timeout 15 sh tools/start-session.sh bare -s 'exec sh tests/session-screen.sh client'
test -s "$test_runtime/invalid-logoff"
test -z "$(find "$test_runtime" -name 'wayland-*' -type s -print)"
printf '%s\n' 'PASS: XPWm Log Off shuts down the connected compositor'

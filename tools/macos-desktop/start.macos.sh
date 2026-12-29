#!/bin/sh
# Records the apps that run, the jobs of the user's launchd domain, and the
# entries of ~/Applications and ~/Library/LaunchAgents, so stop can remove what
# the lease added. Only a lease that asked for macos-desktop runs it, and that
# lease holds the whole machine (whole_machine).
set -eu
# "<pid> <start time> <type> <bundle id> <executable path>" of each app.
lsappinfo list | awk '
	/^ *[0-9]+\) / { b = ""; x = "" }
	/bundleID=/ { b = $0; sub(/.*bundleID=/, "", b); gsub(/"/, "", b); gsub(/ /, "", b) }
	/executable path=/ { x = $0; sub(/.*executable path="/, "", x); sub(/"$/, "", x) }
	/ pid = [0-9]+ .*type="/ {
		t = $0; sub(/.*type="/, "", t); sub(/".*/, "", t)
		for (i = 1; i <= NF; i++) if ($i == "pid") print $(i+2), t, b, x
	}' |
	while read -r pid type bundle exe; do
		echo "$pid $(ps -o lstart= -p "$pid" | tr -s ' ' '_') $type $bundle $exe"
	done > "$HOSTEL_ROOM_DIR/desktop-apps"
launchctl print "gui/$(id -u)" | awk '/^\tservices = \{/ { s = 1; next } s && /^\t\}/ { exit } s { print $NF }' \
	> "$HOSTEL_ROOM_DIR/desktop-jobs"
if [ -d "$HOME/Applications" ]; then
	find "$HOME/Applications" -mindepth 1 -maxdepth 1 -exec basename {} \;
fi > "$HOSTEL_ROOM_DIR/desktop-applications"
if [ -d "$HOME/Library/LaunchAgents" ]; then
	find "$HOME/Library/LaunchAgents" -mindepth 1 -maxdepth 1 -exec basename {} \;
fi > "$HOSTEL_ROOM_DIR/desktop-launchagents"

# Keep the guard local to this lease. It is a convenience for agents, not a sandbox.
bin="$HOSTEL_ROOM_DIR/desktop-bin"
mkdir -p "$bin"
cat > "$bin/osascript" <<'SCRIPT'
#!/bin/bash
set -eu

quote="[\"']"
target="(^|[^[:alnum:]_])(application|app)[[:space:]]*(id[[:space:]]*|\\([[:space:]]*)?$quote(System Events|com\\.apple\\.systemevents)$quote"
next=option
for arg do
	case "$next" in
	skip) next=option; continue ;;
	code) code=$arg; next=option ;;
	option)
		case "$arg" in
		-e) next=code; continue ;;
		-e?*) code=${arg#-e} ;;
		-l|-s) next=skip; continue ;;
		--|-) break ;;
		-*) continue ;;
		*) break ;;
		esac
		;;
	esac
	shopt -s nocasematch
	if [[ $code =~ $target ]]; then
		echo 'Hostel: System Events can open a macOS permission dialog. Use agent-device --platform macos for app controls or hostel screenshot for the desktop.' >&2
		exit 1
	fi
	shopt -u nocasematch
done
exec /usr/bin/osascript "$@"
SCRIPT

cat > "$bin/desktop-dialogs" <<'SCRIPT'
#!/bin/sh
set -eu
# CoreGraphics lists visible windows without sending Apple events.
if ! result=$(/usr/bin/osascript -l JavaScript <<'JS'
ObjC.import('CoreGraphics')
ObjC.import('AppKit')
const windows = ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo(17, 0)))
const hosts = ['com.apple.UserNotificationCenter', 'com.apple.SecurityAgent', 'com.apple.CoreServicesUIAgent']
windows.some(function(w) {
    if (!w.kCGWindowAlpha || !w.kCGWindowBounds.Width || !w.kCGWindowBounds.Height) return false
    const app = $.NSRunningApplication.runningApplicationWithProcessIdentifier(w.kCGWindowOwnerPID)
    return app && !app.isNil() && hosts.includes(ObjC.unwrap(app.bundleIdentifier))
})
JS
); then
	echo 'Cannot inspect system windows. Run hostel screenshot -o desktop.png on the guest.' >&2
	exit 1
fi
if [ "$result" = true ]; then
	echo 'Possible macOS system dialog. Run hostel screenshot -o desktop.png on the guest. Stop input and ask an administrator if a permission prompt blocks the desktop.'
	exit 2
fi
echo 'No known system dialog detected. App dialogs may still be present.'
SCRIPT
chmod 700 "$bin/osascript" "$bin/desktop-dialogs"
"$bin/desktop-dialogs" || {
	case $? in
	2) echo 'HOSTEL_POSSIBLE_SYSTEM_DIALOG=1' ;;
	*) echo 'HOSTEL_DIALOG_CHECK_UNAVAILABLE=1' ;;
	esac >> "$HOSTEL_ROOM_DIR/tool.env"
}

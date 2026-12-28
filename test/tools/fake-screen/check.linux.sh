#!/bin/sh
# Like the ios-simulator check, it needs the result of install; the last line
# is the options.
if ! grep -q "^install" "$HOSTEL_CACHE_DIR/fake-screen.log" 2>/dev/null; then
	echo "fake-screen check: install has not run" >&2
	exit 1
fi
if [ -f "$HOSTEL_CACHE_DIR/retry-check" ]; then
	echo attempt >> "$HOSTEL_CACHE_DIR/check-attempts"
	if [ -f "$HOSTEL_CACHE_DIR/still-failing" ] || [ "$(wc -l < "$HOSTEL_CACHE_DIR/check-attempts")" -lt 3 ]; then
		exit 75
	fi
fi
echo "$HOSTEL_TOOL_ALL_OPTIONS"

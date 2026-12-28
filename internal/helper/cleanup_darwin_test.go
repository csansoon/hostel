package helper

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// Docker E2E machines use /proc. Only a native run can interrupt macOS ps.
func TestCleanupScan(t *testing.T) {
	for _, tc := range []struct {
		name, command, want string
		attempts            int
	}{
		{"recover", "kill -KILL $$", "", 3},
		{"killed", "kill -KILL $$", "signal: killed", 3},
		{"timeout", `if [ "$(wc -l < "$CALLS")" -lt 3 ]; then kill -KILL $$; fi
exec sleep 60`, "after 3 attempts: process scan interrupted: ps timed out after 30s", 3},
		{"exit", "exit 1", "exit status 1", 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			dir := t.TempDir()
			log := filepath.Join(dir, "calls")
			t.Setenv("PATH", dir+":"+os.Getenv("PATH"))
			t.Setenv("CALLS", log)
			t.Setenv("CASE", tc.name)
			script := `#!/bin/sh
if [ "$1" != "-E" ]; then exec /bin/ps "$@"; fi
echo x >> "$CALLS"
if [ "$CASE" = recover ] && [ "$(wc -l < "$CALLS")" -ge 3 ]; then exec /bin/ps "$@"; fi
` + tc.command
			if err := os.WriteFile(filepath.Join(dir, "ps"), []byte(script), 0700); err != nil {
				t.Fatal(err)
			}
			h := helper{root: dir}
			_, _, err := h.cleanupProcesses("a", filepath.Base(dir), true)
			if (err == nil) != (tc.want == "") || err != nil && !strings.Contains(err.Error(), tc.want) {
				t.Fatalf("stop: %v, want %q", err, tc.want)
			}
			calls, err := os.ReadFile(log)
			if err != nil || strings.Count(string(calls), "x") != tc.attempts {
				t.Fatalf("calls %q, %v", calls, err)
			}
		})
	}
}

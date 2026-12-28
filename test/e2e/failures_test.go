//go:build e2e

package e2e

import (
	"fmt"
	"os"
	"os/exec"
	"strings"
	"testing"
	"time"

	"github.com/csansoon/hostel/internal/protocol"
)

const cacheDir = "/home/hostel/hostel/cache"

// marker creates or removes a test marker in the machine cache (see the
// fake-screen scripts).
func (f *fixture) marker(name string, on bool) {
	if on {
		f.c.sh("touch " + cacheDir + "/" + name)
	} else {
		f.c.sh("rm -f " + cacheDir + "/" + name)
	}
}

func (f *fixture) machineID() string {
	return fmt.Sprint(f.s.machine("home/box").ID)
}

// admin runs a command with the admin token.
func (f *fixture) admin(args ...string) result {
	f.e.t.Helper()
	guest := f.e.vars["HOSTEL_TOKEN"]
	f.e.vars["HOSTEL_TOKEN"] = f.s.token
	defer func() { f.e.vars["HOSTEL_TOKEN"] = guest }()
	return f.e.mustHostel(args...)
}

// TestFailures is scenario 20: a failed start of a screen tool returns the
// lease to the waiting line and marks the machine broken; a cleanup failure marks
// the machine and the room broken; admin repair makes a static machine usable again.
func TestFailures(t *testing.T) {
	t.Parallel()
	f := newFixture(t, nil)
	f.marker("fail-start", true)
	r := f.e.hostel("acquire", "fake-screen", "--task", "start fails", "--wait", "40s")
	if r.code != 75 || !strings.Contains(r.stderr, "queued") || !strings.Contains(r.stderr, "machine broken: tool fake-screen: start script exited with code 1") {
		t.Fatalf("acquire with a failing start: %s", r)
	}
	if machine := f.s.machine("home/box"); machine.State != protocol.MachineBroken || !strings.Contains(machine.Reason, "start script exited with code 1") {
		t.Fatalf("machine after the start failure: %+v", machine)
	}
	f.marker("fail-start", false)
	f.admin("admin", "machine", "repair", f.machineID())
	f.acquire()

	// A cleanup failure: the machine and the room are broken; a new lease waits.
	f.marker("fail-stop", true)
	f.e.mustHostel("release")
	f.e.waitFor("machine broken by the cleanup", time.Minute, func() bool {
		machine := f.s.machine("home/box")
		return machine.State == protocol.MachineBroken && strings.Contains(machine.Reason, "stop failed on purpose")
	})
	if room := f.s.machine("home/box").Rooms[0]; room.State != protocol.RoomBroken {
		t.Fatalf("room after the cleanup failure: %+v", room)
	}
	f.e.newRepoNamed("next", defaultRepoFiles())
	if r := f.e.hostel("acquire", "fake-screen", "--task", "next", "--wait", "3s"); r.code != 75 {
		t.Fatalf("a new lease on a broken machine: %s", r)
	}
	f.marker("fail-stop", false)
	f.admin("admin", "machine", "repair", f.machineID())
	f.e.mustHostel("acquire", "fake-screen", "--task", "next")
	// Two successful stops: the cleanup after the failed start (the tool can
	// leave processes), and the repair after the failed stop (a failing stop
	// writes no log line).
	if got := f.c.sh("grep -c '^stop linux' " + cacheDir + "/fake-screen.log"); got != "2" {
		t.Fatalf("successful stops: %s, want 2", got)
	}
}

// TestStaticOffline is scenario 25 (offline after start): the host goes offline
// during preparing; the machine is broken (unreachable), the lease is queued, and
// the machine becomes usable by itself when the host is back.
func TestStaticOffline(t *testing.T) {
	t.Parallel()
	f := newFixture(t, nil)
	f.marker("slow-start", true)
	f.acquireUntil(protocol.LeasePreparing)
	f.c.stop()
	f.e.waitFor("machine unreachable", time.Minute, func() bool {
		machine := f.s.machine("home/box")
		return machine.State == protocol.MachineBroken && machine.Reason == "unreachable"
	})
	if r := f.admin("status"); strings.Contains(r.stdout, "Action required") {
		t.Fatalf("offline machine needs no repair: %s", r)
	}
	if l := f.s.status().Leases; len(l) != 1 || l[0].State != protocol.LeaseQueued {
		t.Fatalf("lease after the host went offline: %+v", l)
	}
	f.c.start()
	f.marker("slow-start", false)
	f.e.mustHostel("acquire", "fake-screen", "--task", "offline")
}

// TestRestart is scenario 17: after kill -9 in each lease state, the lease
// continues correctly and no second machine is created.
func TestRestart(t *testing.T) {
	t.Parallel()
	t.Run("queued and ready", func(t *testing.T) {
		t.Parallel()
		f := newFixture(t, nil)
		f.acquire()
		f.e.newRepoNamed("waits", defaultRepoFiles())
		id := f.queued()
		f.s = f.s.restartAfterKill()
		if l := f.lease(id); l.State != protocol.LeaseQueued {
			t.Fatalf("queued lease after the restart: %s", l.State)
		}
		f.useRepo("repo")
		f.e.mustHostel("run", "--", "true")
		f.e.mustHostel("release")
		f.useRepo("waits")
		f.e.mustHostel("acquire", "fake-screen", "--task", "wait")
	})
	t.Run("preparing", func(t *testing.T) {
		t.Parallel()
		f := newFixture(t, nil)
		f.marker("slow-start", true)
		f.acquireUntil(protocol.LeasePreparing)
		f.s.kill()
		f.marker("slow-start", false)
		f.s = f.s.restart()
		f.acquire()
	})
	t.Run("cleaning", func(t *testing.T) {
		t.Parallel()
		f := newFixture(t, nil)
		id := f.acquire()
		f.marker("slow-stop", true)
		f.e.mustHostel("release")
		f.e.waitFor("lease cleaning", time.Minute, func() bool { return f.lease(id).State == protocol.LeaseCleaning })
		f.s.kill()
		f.marker("slow-stop", false)
		f.s = f.s.restart()
		f.waitRoomFree()
		if l := f.lease(id); l.State != protocol.LeaseReleased {
			t.Fatalf("lease after the cleanup: %s", l.State)
		}
		if f.roomExists() {
			t.Fatal("the room directory exists after the cleanup")
		}
	})
	t.Run("provisioning during the provider call", func(t *testing.T) {
		t.Parallel()
		f := newExternalFixture(t, "", "", map[string]string{"FAKE_DELAY": "20s"}, smallTemplate)
		f.acquireUntil(protocol.LeaseProvisioning)
		f.s = f.s.restartAfterKill()
		f.acquire()
		if machines := f.e.fakeMachines(); len(machines) != 1 {
			t.Fatalf("provider machines after the restart: %v, want one", machines)
		}
	})
}

// TestRestartQueue is scenario 27: the server is down longer than
// poll_timeout; after the restart, no queued lease is cancelled at once.
func TestRestartQueue(t *testing.T) {
	t.Parallel()
	f := newFixture(t, &fixtureOpts{serverKeys: "poll_timeout = \"3s\"\n"})
	f.acquire()
	f.e.newRepoNamed("waits", defaultRepoFiles())
	id := f.queued()
	f.s.stop()
	down := time.Now()
	f.e.waitFor("server down longer than poll_timeout", time.Minute, func() bool { return time.Since(down) > 5*time.Second })
	f.s = f.s.restart()
	r := f.e.hostel("acquire", "fake-screen", "--task", "wait", "--wait", "5s")
	if r.code != 75 || !strings.Contains(r.stderr, "lease "+id+" queued") {
		t.Fatalf("the queued lease after the restart: %s", r)
	}
}

// TestPollNetworkError: a waiting acquire survives a server that stops during
// its long poll and is down for a while; it retries its poll and continues the
// same lease. A short acquire during the outage ends at its --wait.
func TestPollNetworkError(t *testing.T) {
	t.Parallel()
	f := newFixture(t, nil)
	f.acquire()
	f.e.newRepoNamed("waits", defaultRepoFiles())
	id := f.queued()
	var stderr syncBuffer
	cmd := exec.Command(hostelBin, "acquire", "fake-screen", "--task", "wait", "--wait", "110s")
	cmd.Env, cmd.Dir, cmd.Stderr = f.e.environ(), f.e.cwd, &stderr
	if err := cmd.Start(); err != nil {
		t.Fatal(err)
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	t.Cleanup(func() { cmd.Process.Kill() })
	// The first poll answers at once; the second waits for a change.
	f.e.waitFor("the guest polls", time.Minute, func() bool { return strings.Contains(stderr.String(), "lease "+id+" queued") })
	f.s.stop()
	f.e.waitFor("the guest retries", time.Minute, func() bool { return strings.Contains(stderr.String(), "; retrying") })
	// While the server is down, a short acquire still ends at its --wait:
	// failed polls count too.
	start := time.Now()
	if r := f.e.hostel("acquire", "fake-screen", "--task", "wait", "--wait", "3s"); r.code != 75 || time.Since(start) > 20*time.Second {
		t.Fatalf("acquire --wait 3s while the server is down: %s after %s", r, time.Since(start))
	}
	f.s = f.s.restart()
	f.useRepo("repo")
	f.e.mustHostel("release")
	select {
	case err := <-done:
		if err != nil || strings.Contains(stderr.String(), "created") {
			t.Fatalf("acquire of lease %s after the outage: %v\n%s", id, err, stderr.String())
		}
	case <-time.After(2 * time.Minute):
		t.Fatalf("acquire did not finish:\n%s", stderr.String())
	}
	if l := f.lease(id); l.State != protocol.LeaseReady {
		t.Fatalf("lease %s: %s", id, l.State)
	}
}

func TestCleanupUnreadableSessions(t *testing.T) {
	t.Parallel()
	f := newFixture(t, nil)
	f.acquire()
	f.c.sh("cd /home/hostel/hostel/rooms/a && rm -f sessions && mkdir sessions")
	f.e.mustHostel("release")
	f.e.waitFor("failed process scan", time.Minute, func() bool {
		m := f.s.machine("home/box")
		return m.State == protocol.MachineBroken && m.Rooms[0].State == protocol.RoomBroken && strings.Contains(m.Reason, "stop processes: read lease sessions")
	})
}

func TestCheckRecovery(t *testing.T) {
	t.Parallel()
	// Run the shipped simulator check in Docker. Only xcrun is simulated.
	check, err := os.ReadFile("../../tools/ios-simulator/check.macos.sh")
	if err != nil {
		t.Fatal(err)
	}
	xcrun := `xcrun() {
		if [ -f "$HOSTEL_CACHE_DIR/retry-check" ]; then
			echo attempt >> "$HOSTEL_CACHE_DIR/check-attempts"
			if [ -f "$HOSTEL_CACHE_DIR/still-failing" ] || [ "$(wc -l < "$HOSTEL_CACHE_DIR/check-attempts")" -lt 3 ]; then
				return 1
			fi
		fi
		for option in $(echo "$HOSTEL_TOOL_ALL_OPTIONS" | tr ',' ' '); do
			echo "hostel-golden-$option-27.2 (device)"
		done
	}
`
	f := newFixture(t, &fixtureOpts{tools: map[string]map[string]string{"fake-screen": {"check.linux.sh": xcrun + string(check)}}})
	f.marker("retry-check", true)
	f.s = f.s.restart()
	f.s.waitMachine("home/box", protocol.MachineRunning, machineReady)
	if got := f.c.sh("wc -l < " + cacheDir + "/check-attempts"); got != "3" {
		t.Fatalf("attempts: %s", got)
	}
	if got := f.c.sh("grep -c '^install' " + cacheDir + "/fake-screen.log"); got != "1" {
		t.Fatalf("install count: %s", got)
	}
	f.marker("still-failing", true)
	f.s = f.s.restart()
	f.s.waitMachine("home/box", protocol.MachineBroken, machineReady)
	if got := f.c.sh("wc -l < " + cacheDir + "/check-attempts"); got != "6" {
		t.Fatalf("total attempts: %s", got)
	}
	if r := f.admin("status"); !strings.Contains(r.stdout, "Action required: home/box") || !strings.Contains(r.stdout, "after 3 attempts") {
		t.Fatalf("admin status: %s", r)
	}
	if r := f.e.mustHostel("status"); strings.Contains(r.stdout, "Action required") {
		t.Fatalf("member status: %s", r)
	}
	a := f.e.startApp(f.e.home, append(f.e.environ(), "HOSTEL_TOKEN="+f.e.admin)...)
	a.waitFor(30*time.Second, "▌ .+Front desk", "1 broken")
	a.in("2")
	a.waitFor(10*time.Second, "ACTION REQUIRED", "hostel status home/box", "after 3 attempts")
	a.quit()
	f.marker("retry-check", false)
	f.admin("admin", "machine", "repair", f.machineID())
	f.s.waitMachine("home/box", protocol.MachineRunning, machineReady)
	if r := f.admin("status"); strings.Contains(r.stdout, "Action required") {
		t.Fatalf("stale alert: %s", r)
	}
}

func TestCheckRetryTimeout(t *testing.T) {
	t.Parallel()
	tool, err := os.ReadFile("../tools/fake-screen/tool.toml")
	if err != nil {
		t.Fatal(err)
	}
	f := newFixture(t, &fixtureOpts{tools: map[string]map[string]string{"fake-screen": {
		"tool.toml": string(tool) + "\nscript_timeouts = { check = \"8s\" }\n",
		"check.linux.sh": `#!/bin/sh
if [ -e "$HOSTEL_CACHE_DIR/hang-check" ]; then
  if mkdir "$HOSTEL_CACHE_DIR/first-attempt" 2>/dev/null; then exit 75; fi
  exec sleep 60
fi
echo "$HOSTEL_TOOL_ALL_OPTIONS"
`,
	}}})
	f.marker("hang-check", true)
	f.s = f.s.restart()
	m := f.s.waitMachine("home/box", protocol.MachineBroken, time.Minute)
	if !strings.Contains(m.Reason, "timed out") || !strings.Contains(m.Reason, "2 attempts") {
		t.Fatalf("unexpected check failure: %s", m.Reason)
	}
}

//go:build e2e

package windows

import (
	"context"
	"crypto/ed25519"
	"crypto/rand"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/csansoon/hostel/internal/config"
	"github.com/csansoon/hostel/internal/machineops"
	"github.com/csansoon/hostel/internal/provider"
	"github.com/csansoon/hostel/internal/shell"
	"golang.org/x/crypto/ssh"
)

// Use a private socket pair for SSH. No login, service or machine settings
// change on the runner. Only the test process can send shell commands.
func windowsConn(t *testing.T, ctx context.Context) *machineops.Conn {
	t.Helper()
	l, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer l.Close()
	client, err := provider.TCPDial(l.Addr().String())(ctx)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { client.Close() })
	peer, err := l.Accept()
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { peer.Close() })
	if peer.RemoteAddr().String() != client.LocalAddr().String() {
		t.Fatal("unexpected peer")
	}
	l.Close()
	deadline, _ := ctx.Deadline()
	peer.SetDeadline(deadline)
	_, key, err := ed25519.GenerateKey(rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	signer, err := ssh.NewSignerFromKey(key)
	if err != nil {
		t.Fatal(err)
	}
	cfg := &ssh.ServerConfig{NoClientAuth: true}
	cfg.AddHostKey(signer)
	go func() {
		srv, channels, requests, err := ssh.NewServerConn(peer, cfg)
		if err != nil {
			return
		}
		defer srv.Close()
		go ssh.DiscardRequests(requests)
		for ch := range channels {
			session, reqs, err := ch.Accept()
			if err != nil {
				return
			}
			req, ok := <-reqs
			if !ok || req.Type != "exec" {
				session.Close()
				continue
			}
			var args struct{ Command string }
			if ssh.Unmarshal(req.Payload, &args) != nil {
				return
			}
			req.Reply(true, nil)
			cmd := exec.CommandContext(ctx, "powershell", "-NoProfile", "-NonInteractive", "-Command", args.Command)
			cmd.Stdin, cmd.Stdout, cmd.Stderr = session, session, session.Stderr()
			cmd.WaitDelay = 2 * time.Second
			code := uint32(0)
			if err := cmd.Run(); err != nil {
				code = 1
				if cmd.ProcessState != nil {
					code = uint32(cmd.ProcessState.ExitCode())
				}
			}
			session.SendRequest("exit-status", false, ssh.Marshal(struct{ Code uint32 }{code}))
			session.Close()
		}
	}()
	c, err := machineops.Connect(ctx, provider.MachineAccess{User: "test", Dial: func(context.Context) (net.Conn, error) { return client, nil }}, "")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { c.Close() })
	return c
}

func TestDefenderUpload(t *testing.T) {
	for _, history := range []bool{true, false} {
		name := "unavailable"
		if history {
			name = "quarantine"
		}
		t.Run(name, func(t *testing.T) {
			ctx, cancel := context.WithTimeout(t.Context(), time.Minute)
			defer cancel()
			home := t.TempDir()
			// A file in place of the bin directory makes the real upload fail.
			if err := os.Mkdir(filepath.Join(home, "hostel"), 0700); err != nil {
				t.Fatal(err)
			}
			if err := os.WriteFile(filepath.Join(home, "hostel", "bin"), nil, 0600); err != nil {
				t.Fatal(err)
			}
			dir := filepath.Join(home, "TestDefender")
			if err := os.Mkdir(dir, 0700); err != nil {
				t.Fatal(err)
			}
			body := "throw 'history unavailable'"
			if history {
				body = `[pscustomobject]@{ActionSuccess=$true; CleaningActionID=2; InitialDetectionTime=Get-Date; Resources=@("file:_$env:TEST_HELPER")}`
			}
			if err := os.WriteFile(filepath.Join(dir, "TestDefender.psm1"), []byte("function Get-MpThreatDetection { "+body+" }"), 0600); err != nil {
				t.Fatal(err)
			}
			t.Setenv("PSModulePath", home)
			m := machineops.Machine{Conn: windowsConn(t, ctx), OS: config.OSWindows, Home: home, Shell: shell.PowerShell}
			t.Setenv("TEST_HELPER", m.HelperPath())
			exe, err := os.Executable()
			if err != nil {
				t.Fatal(err)
			}
			_, err = m.Sync(ctx, machineops.Upload{HelperFile: exe})
			if err == nil || !strings.Contains(err.Error(), "upload helper: exit code") || strings.Contains(err.Error(), "Defender recently quarantined") != history {
				t.Fatalf("unexpected Sync error: %v", err)
			}
		})
	}
}

package helper

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"github.com/csansoon/hostel/internal/config"
)

// Remove this backport when the pin includes AppKit initialization and
// https://github.com/callstack/agent-device/pull/6106. Only edit Hostel's mise copy.
func (h *helper) patchMacClicks() error {
	dir := filepath.Join(h.root, "cache", "mise", "installs", "npm-agent-device", config.AgentDeviceVersion,
		"node_modules", "agent-device", "dist", "apple", "runner", "AgentDeviceRunner", "AgentDeviceRunnerUITests")
	const class = "final class RunnerTests: XCTestCase {"
	const setup = class + `
#if os(macOS)
  override class func setUp() {
    super.setUp()
    MainActor.assumeIsolated { _ = NSApplication.shared }
  }
#endif`
	const tap = "    interactionCoordinate(app: app, x: x, y: y).tap()"
	const click = `#if os(macOS)
    interactionCoordinate(app: app, x: x, y: y).click()
#else
` + tap + `
#endif`
	for _, edit := range []struct{ file, before, after string }{
		{"RunnerTests.swift", class, setup},
		{"RunnerTests+Interaction.swift", "      coordinate.tap()", "      coordinate.click()"},
		{"RunnerTests+Interaction.swift", tap, click},
	} {
		path := filepath.Join(dir, edit.file)
		data, err := os.ReadFile(path)
		if err != nil {
			return fmt.Errorf("read macOS runner %s: %w", edit.file, err)
		}
		src := string(data)
		if strings.Contains(src, edit.after) {
			continue
		}
		if strings.Count(src, edit.before) != 1 {
			return fmt.Errorf("unexpected %s in agent-device %s: check the macOS click patch", edit.file, config.AgentDeviceVersion)
		}
		if err := writeFileAtomic(path, []byte(strings.Replace(src, edit.before, edit.after, 1)), 0o644); err != nil {
			return fmt.Errorf("patch macOS runner %s: %w", edit.file, err)
		}
	}
	return nil
}

The macOS desktop, for Mac apps (also Mac Catalyst apps). The lease takes the
whole machine. Do not use System Events to drive the UI. macOS can ask for
permission to let sshd-keygen-wrapper control System Events. Use agent-device
instead. Build the app, open a fresh window, then control it:

  hostel acquire xcode macos-desktop --task "QA the Mac app"
  hostel run -- 'xcodebuild -scheme MyApp -derivedDataPath build build'
  hostel run -- 'open -F build/Build/Products/Debug/MyApp.app'
  hostel run -- 'agent-device open <bundle id> --platform macos'
  hostel run -- 'agent-device snapshot -i --platform macos'
  hostel run -- 'agent-device click "id=save" --platform macos'

Keep the final app in the room. If DerivedData is in the shared cache, add
CONFIGURATION_BUILD_DIR="$HOSTEL_WORK_DIR/products" to xcodebuild and open
"$HOSTEL_WORK_DIR/products/MyApp.app". After agent-device open, check the
running executable before testing. Replace MyApp with the executable name:

  hostel run -- 'ps -ax -o comm= | grep "[/]MyApp.app/Contents/MacOS/MyApp"'

Stop if the path does not match the build you opened.

The first agent-device command of a lease takes about 30 s. If a command says
that the runner is still finishing an earlier command, wait a few seconds and
run it again. "hostel screenshot" shows the whole desktop.

If input has no effect, stop before retrying. Check for system dialogs:

  hostel run -- desktop-dialogs
  hostel screenshot -o desktop.png

The first command checks for visible system alert windows. Exit 2 means a
possible dialog. Exit 1 means the check failed. An app snapshot or a clear
check can miss a prompt. Inspect the whole desktop before sending more input.

- For a permission or password prompt, do not click Allow or type credentials.
  Stop the command that triggered it. If the prompt stays, release the lease
  and report the machine name, time and prompt type to the administrator.
- For a Reopen prompt, confirm it belongs to your test app. Choose Don't
  Reopen only for that app. Use open -F with the exact app path to launch
  without restoring old windows. Verify the result before resuming.
- Do not send blind clicks or assume a fixed screen scale. Keep screenshots
  private. They can contain data from outside the app.

Logs: "log show" and "log stream" need an administrator. Start the app's
executable in a job with OS_ACTIVITY_DT_MODE=YES to get its os_log lines on
stderr:

  hostel run --detach -- 'OS_ACTIVITY_DT_MODE=YES MyApp.app/Contents/MacOS/MyApp'

At the release, Hostel ends the apps and the launchd agents that the lease
started, and removes the apps and launch agents that it added to
~/Applications and ~/Library/LaunchAgents. Hostel also unregisters room apps
and cached Xcode products under Build/Products from LaunchServices. It keeps
the cached files. Other files in the home directory
stay for the next lease, also of another user: app settings, keychain items,
"Always allow" answers, and browser profiles. Do not sign in to real accounts.
Start Chrome with a profile in the room, so that cleanup deletes it:

  hostel run -- 'open -na "Google Chrome" --args --user-data-dir="$HOSTEL_WORK_DIR/../chrome"'

A lease without macos-desktop does not get this cleanup: open apps only in a
macos-desktop lease.

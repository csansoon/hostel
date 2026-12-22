# Set up a new Mac for Hostel

This guide takes a new or erased Mac to a machine that takes leases. Follow the
parts in order: each part ends with a check, and the Mac gets no lease before the
last part.

![The eight parts of the setup, and where you do each one](images/mac-setup/overview.svg)

The pictures are drawings. Your macOS version can look a little different.

## Before you begin

You need:

- **A Mac with Apple silicon** and macOS 26 or later. Use a Mac with no personal
  data: files outside a lease's directory stay for the next lease.
- **Its charger**, for a MacBook. It stays connected, with the lid open.
- **About 60 GB of free disk space** for all tools. More is better.
- **A Hostel admin.** This is you, or a person who can send you the join command
  (part 6).
- **For signed apps only:** an Account Holder or Admin of your Apple Developer
  team (part 5).

Plan half a day. Most of that time is downloads.

The Mac gets two accounts. You make the first one. Hostel makes the second one.

![The two accounts of the Mac: admin and hostel](images/mac-setup/accounts.svg)

This guide uses these example names. Replace them with your own:

| Example | Meaning |
|---|---|
| `admin` | Your administrator account on the Mac |
| `office-mac` | The name of the Mac, in macOS and in Hostel |

## Part 1. Start the Mac

*On the new Mac.*

1. Turn on the Mac and connect it to the network.
2. Follow Setup Assistant. These answers are important:

   | Screen | Answer |
   |---|---|
   | Apple Account | **Set Up Later**, then **Skip** |
   | Create a Mac Account | Any name except `hostel`, for example `admin`. Use a strong password and keep it in your password manager. |
   | FileVault | **Not Now** |
   | Siri, Screen Time, analytics | Skip them |

**Why no Apple Account?** With iCloud and Find My, Activation Lock connects the
Mac to one person.

**Why no FileVault?** The `hostel` account must log in by itself after a restart,
and macOS does not allow that with FileVault. The disk is then not encrypted, so
keep the Mac in a safe place.

> [!NOTE]
> If you see "Activate Mac" and no Wi-Fi menu, or a "Remote Management" screen,
> see [Problems](#problems).

**Check:** you see the desktop of your `admin` account.

## Part 2. Prepare macOS

*On the new Mac, as `admin`.*

1. Open **System Settings > General > Software Update** and install all updates.
2. On the same page, click **(i)** next to **Automatic Updates**. Turn off
   **Install macOS updates**, so that the Mac does not restart during a lease.
3. Open **System Settings > Privacy & Security > FileVault**. It must be off.
4. Open **Terminal**. Set the name of the Mac (letters, digits, and dashes only):

   ```sh
   NAME=office-mac
   sudo scutil --set ComputerName "$NAME"
   sudo scutil --set LocalHostName "$NAME"
   sudo scutil --set HostName "$NAME"
   ```

5. Stop the Mac and its display from sleeping:

   ```sh
   sudo pmset -a sleep 0 displaysleep 0 disksleep 0
   ```

**Check:** both values in this output are `0`:

```sh
pmset -g | grep -E "displaysleep| sleep"
```

## Part 3. Install Xcode

*On the new Mac, as `admin`. Skip this part if the Mac gives only Android tools.*

Hostel does not download Xcode. You install it.

1. **Select the version.** Your projects need a minimum version, and each Xcode
   needs a minimum macOS version. See
   [Apple's table](https://developer.apple.com/support/xcode/). If you have other
   Macs in Hostel, use the same version on all of them.
2. **Install it** in one of these two ways:

   - **App Store** (the latest version). Sign in to the App Store app only, not in
     System Settings. Then turn off automatic updates in **App Store > Settings**,
     so that Xcode does not change during a lease.
   - **Apple's download page** (any version, no account on the Mac). Download the
     `.xip` from [developer.apple.com](https://developer.apple.com/download/all/?q=Xcode).
     Do not select a beta. Then:

     ```sh
     cd ~/Downloads
     xip --expand Xcode_*.xip
     sudo mv Xcode.app /Applications/
     ```

3. **Prepare it.** Run these lines one at a time. The last one downloads several
   gigabytes:

   ```sh
   sudo xcode-select -s /Applications/Xcode.app
   sudo xcodebuild -license accept
   sudo xcodebuild -runFirstLaunch
   xcodebuild -downloadPlatform iOS
   ```

Do not create simulators. Hostel creates and deletes its own.

**Check:** the first command shows your version, and the second one lists an iOS
runtime:

```sh
xcodebuild -version
xcrun simctl list runtimes
```

## Part 4. Allow screenshots and UI control

*On the new Mac, as `admin`. For the tools `macos-desktop` and `ios-simulator`.*

Leases take screenshots through SSH. macOS must allow that for the SSH program.

1. Open **System Settings > Privacy & Security > Screen & System Audio Recording**
   and click **+**.
2. Press **Cmd-Shift-G** and paste the full path:

   ```
   /usr/libexec/sshd-keygen-wrapper
   ```

3. Press Enter, then click **Open**.
4. Make sure that its switch is on.

![Add sshd-keygen-wrapper with its full path](images/mac-setup/screen-recording.svg)

5. In Terminal, let test tools control the screen without a password:

   ```sh
   sudo automationmodetool enable-automationmode-without-authentication
   ```

6. Install the apps that your tests need in `/Applications`, for example Google
   Chrome. Leases cannot install apps there.

**Check:** `automationmodetool` says that this device **does not require** user
authentication.

## Part 5. Register the Mac with Apple (only for signed apps)

*For the tool `apple-signing`. Skip this part if you do not sign apps on this Mac.*

1. On the new Mac, show its Provisioning UDID and copy it:

   ```sh
   system_profiler SPHardwareDataType | grep "Provisioning UDID"
   ```

2. In a browser, on any computer, open
   [Certificates, Identifiers & Profiles > Devices](https://developer.apple.com/account/resources/devices/list).
   Sign in as an **Account Holder** or **Admin**, and select the correct team.
3. Look for the UDID in the list. If it is there, this part is done.
4. Click **+** and fill in the form. Click **Continue**, then **Register**.

![The form to register a device in the Apple Developer account](images/mac-setup/apple-device.svg)

> [!IMPORTANT]
> A team can register 100 Macs in each membership year. When you disable a Mac,
> you do not get its place back. Check the UDID before you click Register.

The server also needs a certificate and an API key. You add them one time for all
Macs: [Signing](machine-setup.md#37-signing-optional).

**Check:** the Mac is in the Devices list.

## Part 6. Join the server

![Make the join command on your own computer, copy it, and run it on the new Mac](images/mac-setup/join.svg)

### Make the join command

*On the computer of a Hostel admin, not on the new Mac.*

1. Select the tools that the Mac will give to leases:

   | Tool | Gives |
   |---|---|
   | `xcode` | Builds of Apple apps |
   | `ios-simulator` | iPhone and iPad simulators |
   | `macos-desktop` | Tests of Mac apps on the desktop |
   | `apple-signing` | Signed builds (part 5) |
   | `android-sdk`, `android-emulator` | Android builds and emulators |
   | `jdk:21`, `node:22`, … | Other tools, with their version |

2. Run this command with your name and your tools:

   ```sh
   hostel config machines add office-mac \
     --tool xcode --tool ios-simulator --tool macos-desktop \
     --tool android-emulator --tool jdk:21
   ```

   Or use the Hostel app: run `hostel`, open **Rooms**, and press **+**.

3. Copy the whole line below **macOS or Linux**. It starts with `curl`.
4. Send it to the new Mac, for example with your password manager.

> [!WARNING]
> The line contains a secret code. Anybody who has it can add a computer to your
> server. Send it only in private. The code works once, for 24 hours.

### Run it on the new Mac

*On the new Mac, as `admin`.*

1. Paste the line in Terminal, press Enter, and type the `admin` password. It must
   end with `Done: … connects to …`. If a step fails, fix it and run the same line
   again.
2. Let the new `hostel` account use the developer tools:

   ```sh
   sudo DevToolsSecurity -enable
   sudo dseditgroup -o edit -a hostel -t user _developer
   ```

**Check:** the log says `connected to the gateway`:

```sh
tail -5 /var/log/hostel-machine-connect.log
```

The log also says `connection refused`, and Hostel shows the Mac as `offline`.
**This is correct for now.** Remote Login is still off, so the Mac gets no leases
while you complete part 7.

## Part 7. Set up the hostel desktop

The `hostel` desktop must always be on the screen: no login window, no screen
saver, no sleep.

### Log in automatically

*On the new Mac, as `admin`.*

1. Open **System Settings > Users & Groups**. Click **(i)** next to **Hostel** and
   reset its password. Hostel made a random password that nobody knows. Keep the
   new one in your password manager.
2. Set **Automatically log in as** to **Hostel** and type the new password.

![Users and Groups: reset the password of Hostel, then select Hostel for automatic login](images/mac-setup/automatic-login.svg)

3. Restart the Mac. The desktop of `hostel` must open without a password.
4. If Setup Assistant opens, skip the Apple Account and FileVault again.

### Turn off the screen saver and the lock

*On the new Mac, now as `hostel`. These settings are separate for each account.*

1. Open **System Settings > Lock Screen** and set every value to **Never**:

![Lock Screen settings of the hostel account: all values are Never](images/mac-setup/lock-screen.svg)

2. Open Terminal and turn off the screen saver directly too. The setting above does
   not always work alone:

   ```sh
   defaults -currentHost write com.apple.screensaver idleTime -int 0
   defaults -currentHost read com.apple.screensaver idleTime
   ```

   The second line must print `0`.
3. Quit Terminal with **Cmd-Q**.

**Check:** do not touch the Mac for 30 minutes. You must still see the desktop with
its menu bar and Dock. If you see only a wallpaper, the screen saver started: do
this section again.

## Part 8. Open the Mac to leases

Remote Login is the last switch. When it is on, the server can reach the Mac,
install its tools, and give it to leases.

### Turn on Remote Login

*On the new Mac, as `hostel`. macOS asks for the name and password of `admin`.*

1. Open **System Settings > General > Sharing**. Turn on **Remote Login**, then
   click **(i)** next to it.
2. Set **Allow access for** to **Only these users**.
3. Click **+** and add **Hostel**. Remove all other users and groups that you do not
   need.

![Remote Login: on, only for the Hostel user](images/mac-setup/remote-login.svg)

Leave the Mac like this: the `hostel` desktop on the screen, the charger connected,
and the lid open. Do not log out.

### Wait for the tools

*On your own computer.*

```sh
hostel status office-mac
```

The server finds the Mac within a few minutes and installs the tools. This can take
15 minutes or more. The state goes from `offline` to `provisioning`, then to `free`,
or to `in use` if a lease was waiting.

If the state is `broken`, read the line **Reason**, fix the cause, and run:

```sh
hostel config machines repair office-mac
```

### Test it

*On your own computer, in a small Git repository.*

```sh
hostel acquire macos-desktop --task "check the new Mac"
hostel info                      # the machine must be your new Mac
hostel screenshot -o check.png
hostel release
```

If `hostel info` shows another Mac, release the lease and try again when only the
new Mac is free.

**Check:** `check.png` shows the desktop of `hostel`, not a wallpaper or a login
window. **The Mac is ready.**

## Keep it healthy

**Update macOS or Xcode** by hand, when the Mac has no lease:

1. On your own computer, stop new leases, and wait until the Mac has no lease:

   ```sh
   hostel config machines drain office-mac
   ```

2. On the Mac, log in as `admin` and install the update. For a new Xcode, do part 3,
   step 3 again.
3. Restart the Mac, so that the `hostel` desktop comes back. Do the check of part 7
   again: an update can change these settings.
4. Allow leases again:

   ```sh
   hostel config machines undrain office-mac
   ```

**Do not** close the lid, log out of `hostel`, or leave the Mac in another account.

## Problems

| You see | Do this |
|---|---|
| **"Activate Mac", and no Wi-Fi menu** | Wait two minutes, then click Restart. If there is still no menu, use a network cable with an adapter. Or start Recovery: turn off the Mac, hold the power button until "Loading startup options" shows, then click Options and Continue. Connect to Wi-Fi there. |
| **The Mac asks for the Apple Account of another person** | This is Activation Lock. The last owner must remove it. |
| **"Remote Management" in Setup Assistant** | Your organization manages this Mac. Ask its administrator if automatic login is allowed, and if FileVault and the screen lock can stay off. |
| **macOS says that Xcode is not compatible** | Select another version in [Apple's table](https://developer.apple.com/support/xcode/), or update macOS. |
| **`sshd-keygen-wrapper` is not found** | Type the full path, `/usr/libexec/sshd-keygen-wrapper`. Or run `open -R /usr/libexec/sshd-keygen-wrapper`, and drag the file from Finder into the list. |
| **"Automatically log in as" is not available** | Turn off FileVault, and wait until it finishes. |
| **The Mac stays `offline`** | Make sure that Remote Login is on, with Hostel in its list. Then read `/var/log/hostel-machine-connect.log` on the Mac. |
| **`broken`: the `xcode` check failed** | Do the check of part 3, then repair the machine. |
| **`broken`: `ios-simulator`, "Incompatible device"** | The Mac has a second iOS runtime for only one iPhone model, and the server has an old Hostel version. Update the server. Or find the extra runtime with `xcrun simctl runtime list`, delete it with `xcrun simctl runtime delete <its ID>`, and repair the machine. |
| **Screenshots show only a wallpaper** | The screen saver is on, or the display sleeps. Do the end of part 7 again, and the check of part 2. |
| **Screenshots fail, or show no windows** | Do part 4, steps 1 to 4 again. |
| **A signed build does not accept the Mac** | Compare the UDID of the Mac with the Devices list (part 5). |

More options, for example more than one Xcode, app permissions, and lease users:
[Machine setup](machine-setup.md).

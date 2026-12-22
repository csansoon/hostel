# Hostel

[![Latest release](https://img.shields.io/github/v/release/csansoon/hostel)](https://github.com/csansoon/hostel/releases)

Short, temporary, exclusive access to remote machines for coding agents.

![Guests (agents on your machines) check in at the Hostel front desk, wait for their turn, and get a machine with the tools that they need (Android, iOS, macOS, Windows)](docs/images/hostel.gif)

- **Your agent borrows a machine** for a build, a UI check, or a device test on
  iOS, Android, macOS, Windows, or Linux. The code stays on your computer:
  Hostel sends the changed files.
- **Many agents share few machines.** Each lease is exclusive. The others wait
  in one line, with priorities and wait estimates.
- **You choose the machines**: your own computers, Azure virtual machines, or
  on-demand cloud machines. Hostel cleans up after each lease.

## What it looks like

Your agent borrows an iPhone simulator, tests the app, and gives it back:

```sh
hostel acquire ios-simulator:iphone-17-pro --task "check the sign-in screen"
hostel run -- 'xcodebuild test -scheme MyApp -destination "id=$SIMULATOR_UDID"'
hostel screenshot -o screen.png
hostel release
```

You see who uses each machine, and who waits, in the app:

<img src="docs/images/app-rooms.png" width="640" alt="The Rooms screen of the Hostel app: a list of machines with their CPU and memory use, and the person and task in each room">

To try the app with made-up data and no server, [install Hostel](#1-install) and
run `hostel --demo`.

## Get started

You need an invite code from the admin of a Hostel server. No server yet?
[Set one up](#run-your-own-server) first.

### 1. Install

macOS and Linux:

```sh
curl -fsSL https://raw.githubusercontent.com/csansoon/hostel/main/install.sh | sh
```

Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/csansoon/hostel/main/install.ps1 | iex
```

Open a new terminal. If it does not find `hostel`, add the folder that the
installer named to your `PATH`. To update later, run `hostel update`.

### 2. Connect

Run `hostel`, choose **Check in**, and paste your invite code (it starts with
`hostel1-`). Your agents use the same connection. In the app, `?` shows all keys.

### 3. Tell your agents

Add this to the instructions file of your agents (for example `AGENTS.md` or
`CLAUDE.md`):

```markdown
## Remote machines (Hostel)

This computer can borrow remote machines for builds, UI QA, and device tests.
Before the first use in a session, run `hostel agent-guide` and follow it. Ask
only for the tools that you need; ask for a screen tool only to see the app.
Always run `hostel release` when you are done.
```

Then ask your agent, for example: "Test the sign-in screen on an iPhone with
Hostel."

## Run your own server

The server runs on a Linux machine that your computers can reach. Your coding
agent can set it up:

> Read the skills at https://github.com/csansoon/hostel/tree/main/skills and set
> up Hostel for me: a server on my VPS, my Mac as an iOS machine, and an invite for
> me.

To do it yourself, follow the [server guide](docs/deploy-vps.md).

## Add machines

To add your own computer, an admin opens **Rooms** in the app and presses `+`.
Azure and on-demand machines use the commands in their guides.

| Machine | Guide |
|---|---|
| Mac | [Step by step, from a new Mac](https://htmlpreview.github.io/?https://github.com/csansoon/hostel/blob/main/docs/mac-setup.html) ([source](docs/mac-setup.html)) |
| Windows computer | [Windows setup](docs/machine-setup.md#4-windows) |
| Linux computer | [Linux setup](docs/machine-setup.md#5-linux) |
| Azure virtual machine | [Azure setup](docs/machine-setup.md#9-azure-machines) |
| On-demand cloud machine | [Namespace](docs/machine-setup.md#7-on-demand-machines), or [your own provider script](docs/design.md#external-provider-contract) |

## Learn more

**Use Hostel**

- [Skills](skills/): each task in detail, for agents and for people. Start with
  [`hostel`](skills/hostel/SKILL.md).
- [Troubleshooting](skills/hostel-troubleshoot/SKILL.md): offline machines, long
  waits, and common errors.

**Work on Hostel**

- [AGENTS.md](AGENTS.md): the rules and commands for development.
- [Design](docs/design.md), [requirements](docs/requirements.md), and
  [milestones](docs/plan.md).

## License

[MIT](LICENSE)

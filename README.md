# Hostel

[![Latest release](https://img.shields.io/github/v/release/csansoon/hostel)](https://github.com/csansoon/hostel/releases)

Short, temporary, exclusive access to remote machines for coding agents.

Your agents often need something that your computer does not have, or has only
once: an iOS simulator, an Android emulator, a Mac, or a Windows desktop. Hostel
shares a group of machines between all your agents, and your team's. Each agent
gets a machine only for itself, builds and tests the app there, and gives it back.

| Start here | |
|---|---|
| **I have an invite code** | [Use Hostel](#use-hostel): install it, connect, and tell your agent. |
| **My team has no server yet** | [Set up your own Hostel](#set-up-your-own-hostel): a server, your machines, and your team. |
| **I only want to look** | [Install it](#1-install), then run `hostel --demo`: the app with made-up data, without a server. |

## How it works

![Agents from two computers check in at the Hostel front desk, wait for their turn, and each get a room on a machine with the tools that they need (iOS, Android, macOS, Windows)](docs/images/hostel.gif)

1. **Ask.** An agent asks for tools, for example "an iPhone simulator". Many agents
   can ask at the same time, from one computer or from many.
2. **Wait.** If a machine with these tools is free, the agent gets it immediately. If
   not, the agent waits for its turn and sees an estimate of the time. Agents wait
   only for machines that they can use: a line for the iPhone simulator does not stop
   an agent when an Android machine is free for it.
3. **Work.** Hostel sends the agent's code to the machine. The agent builds the app,
   uses it, and takes screenshots. No other agent can use its room.
4. **Leave.** The agent gives the room back, or Hostel takes it back after 10
   minutes without use. Hostel cleans it, and the next agent gets it.

## Use Hostel

For this you need an invite code from the admin of your Hostel server.

### 1. Install

macOS and Linux:

```sh
curl -fsSL https://raw.githubusercontent.com/csansoon/hostel/main/install.sh | sh
```

Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/csansoon/hostel/main/install.ps1 | iex
```

Then open a new terminal. If it does not find `hostel`, add the folder that the
installer named to your `PATH`.

### 2. Connect

Run `hostel`, choose **Check in**, and paste your invite code (it starts with
`hostel1-`). All agents on this computer use the same connection.

### 3. Tell your agent

Send this message to your agent once:

```text
You can now use Hostel to borrow remote machines for builds, UI checks, and
device tests. Run `hostel agent-guide` to learn how it works. Then save what you
need to know in your persistent memory or instructions, so that you can use
Hostel in future sessions without reading the guide again.
```

**That is all.** Now ask for what you want: "Test the sign-in screen on an iPhone
and on an Android tablet."

To see who uses each machine and who waits, run `hostel`. To update it, run
`hostel update`.

<img src="docs/images/app-rooms.png" width="640" alt="The Rooms screen of the Hostel app: a list of machines with their CPU and memory use, and the person and task in each room">

## Set up your own Hostel

Do this once for your team. Your coding agent can help you. Send it this message,
with your own machines:

> Read the skills at https://github.com/csansoon/hostel/tree/main/skills and help
> me set up Hostel: a server on my VPS, my Mac as a machine for iOS, and this
> computer as a client.

Or do the steps yourself:

1. **Start the server.** Use a Linux machine that is always on and that all the
   computers can reach. Follow the [server guide](docs/deploy-vps.md). At the end,
   you get an invite code for yourself.
2. **Connect your computer.** Follow [Use Hostel](#use-hostel) with that code.
3. **Add machines** that agents can borrow. Each type has a guide:

   | Machine | Guide |
   |---|---|
   | Mac | [Step by step, from a new Mac](https://htmlpreview.github.io/?https://github.com/csansoon/hostel/blob/main/docs/mac-setup.html) ([source](docs/mac-setup.html)) |
   | Windows computer | [Windows setup](docs/machine-setup.md#4-windows) |
   | Linux computer | [Linux setup](docs/machine-setup.md#5-linux) |
   | Azure virtual machine | [Azure setup](docs/machine-setup.md#9-azure-machines) |
   | On-demand cloud machine | [Namespace](docs/machine-setup.md#7-on-demand-machines), or [your own provider script](docs/design.md#external-provider-contract) |

4. **Invite your team.** In the app, open **Front desk**, then **Guests**, and choose
   **Invite a guest**. Each person follows [Use Hostel](#use-hostel) with their code.

## Learn more

- [Skills](skills/): each task in detail, for agents and for people.
- [Troubleshooting](skills/hostel-troubleshoot/SKILL.md): offline machines, long
  waits, and common errors.
- To work on Hostel itself: [AGENTS.md](AGENTS.md), [design](docs/design.md),
  [requirements](docs/requirements.md), and [milestones](docs/plan.md).

## License

[MIT](LICENSE)

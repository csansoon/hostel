# Hostel

[![Latest release](https://img.shields.io/github/v/release/csansoon/hostel)](https://github.com/csansoon/hostel/releases)

Short, temporary, exclusive access to remote machines for coding agents.

![Guests (agents on your machines) check in at the Hostel front desk, wait for their turn, and get a machine with the tools that they need (Android, iOS, macOS, Windows)](docs/images/hostel.gif)

## What is Hostel?

Your coding agents work on your computer. To test their work, they often need
something that your computer does not have, or has only once: an iOS simulator, an
Android emulator, a Mac, or a Windows desktop. When many agents work at the same
time, they block each other.

Hostel shares a group of machines between all your agents, and your team's. An
agent asks for what it needs, gets a machine only for itself, builds and tests the
app there, and gives the machine back.

## How it works

```mermaid
flowchart LR
    subgraph clients["Your computers"]
        A["Agents and your code"]
    end
    subgraph server["Hostel server"]
        Q["Waiting line"]
    end
    subgraph machines["Machines"]
        M1["Mac"]
        M2["Windows"]
        M3["Linux"]
        M4["Cloud"]
    end
    A <--> Q
    Q <--> M1
    Q <--> M2
    Q <--> M3
    Q <--> M4
```

1. **Ask.** The agent asks for tools, for example "an iPhone simulator".
2. **Wait.** The server finds a free machine that has them. If all are in use, the
   agent waits in line and sees an estimate of the time.
3. **Work.** Hostel sends the agent's code to the machine. The agent builds the app,
   uses it, and takes screenshots. The app can reach the local servers on your
   computer.
4. **Leave.** The agent gives the machine back, or Hostel takes it back after 10
   minutes without use. Hostel cleans up, and the next agent gets the machine.

The code on your computer stays the original. Agents get no permanent access to a
machine.

## Set it up

**Does your team already have a Hostel server?** Ask its admin for an invite code,
and do only step 2.

**Do you start from zero?** Do all the steps, or let your coding agent help you.
Send it this message, with your own machines:

> Read the skills at https://github.com/csansoon/hostel/tree/main/skills and help
> me set up Hostel: a server on my VPS, my Mac as a machine for iOS, and this
> computer as a client.

### 1. Start the server

You need one server for the whole team, on a Linux machine that is always on and
that all the computers can reach. Follow the [server guide](docs/deploy-vps.md). At
the end, you get an invite code for yourself.

### 2. Connect your computer

Do this on each computer where agents work. On macOS and Linux:

```sh
curl -fsSL https://raw.githubusercontent.com/csansoon/hostel/main/install.sh | sh
```

On Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/csansoon/hostel/main/install.ps1 | iex
```

Then open a new terminal, run `hostel`, choose **Check in**, and paste your invite
code (it starts with `hostel1-`). If the terminal does not find `hostel`, add the
folder that the installer named to your `PATH`.

### 3. Add machines

Add each machine that agents can borrow:

| Machine | Guide |
|---|---|
| Mac | [Step by step, from a new Mac](https://htmlpreview.github.io/?https://github.com/csansoon/hostel/blob/main/docs/mac-setup.html) ([source](docs/mac-setup.html)) |
| Windows computer | [Windows setup](docs/machine-setup.md#4-windows) |
| Linux computer | [Linux setup](docs/machine-setup.md#5-linux) |
| Azure virtual machine | [Azure setup](docs/machine-setup.md#9-azure-machines) |
| On-demand cloud machine | [Namespace](docs/machine-setup.md#7-on-demand-machines), or [your own provider script](docs/design.md#external-provider-contract) |

### 4. Invite your team

In the app, open **Front desk**, then **Guests**, and choose **Invite a guest**.
Send the code to the person. They do step 2.

## Use it

Tell your agent about Hostel once. Send it this message:

```text
You can now use Hostel to borrow remote machines for builds, UI checks, and
device tests. Run `hostel agent-guide` to learn how it works. Then save what you
need to know in your persistent memory or instructions, so that you can use
Hostel in future sessions without reading the guide again.
```

After that, ask for what you want: "Test the sign-in screen on an iPhone and on an
Android tablet." The agent does the rest.

To see who uses each machine and who waits, run `hostel`:

<img src="docs/images/app-rooms.png" width="640" alt="The Rooms screen of the Hostel app: a list of machines with their CPU and memory use, and the person and task in each room">

To look at the app before you have a server, run `hostel --demo`. To update Hostel
on your computer, run `hostel update`.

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

# The desktop program must run: SSH sessions have no screen, and "desktop",
# winapp, and the screenshot use the program in the desktop session (the
# Hostel desktop task, docs/machine-setup.md, section 4.4).
$ErrorActionPreference = 'Stop'
$root = Split-Path $env:HOSTEL_CACHE_DIR
$file = Join-Path $root 'desktop.json'
$exe = Join-Path $root 'bin\hostel.exe'
# The program of the current helper: after a helper update, the old program
# removes its desktop.json within 2 s, and the desktop task starts the new one
# within 10 s. So the file must be newer than the helper, and its address must
# accept a connection.
function Get-DesktopProgram {
	$script:listenerReachable = $false
	$script:desktopPID = 0
	try {
		$f = Get-Item $file -ErrorAction Stop
		if ($f.LastWriteTimeUtc -lt (Get-Item $exe).LastWriteTimeUtc) { return }
		$record = Get-Content $file -Raw | ConvertFrom-Json
		$script:desktopPID = [int]$record.pid
		$addr = $record.addr
		if ($addr -notmatch '^127\.0\.0\.1:[0-9]+$') { return }
		$port = [int]($addr.Split(':')[1])
		$c = New-Object Net.Sockets.TcpClient
		try {
			if (-not $c.ConnectAsync('127.0.0.1', $port).Wait(1000)) { return }
		} finally { $c.Dispose() }
		$script:listenerReachable = $true
		# A disconnected session can still have its own copy of the program.
		# The non-interactive machine account cannot open a CIM session.
		$rows = & "$env:SystemRoot\System32\netstat.exe" -ano -p TCP
		if ($LASTEXITCODE -ne 0) { return }
		$pattern = '^\s*TCP\s+' + [regex]::Escape($addr) + '\s+0\.0\.0\.0:0\s+\S+\s+([1-9][0-9]*)\s*$'
		$owners = @(foreach ($row in $rows) {
			if ($row -match $pattern) { [int]$Matches[1] }
		})
		if ($owners.Count -ne 1) { return }
		$program = Get-Process -Id $owners[0] -ErrorAction Stop
		if ($program.Path -eq $exe) { return $program }
	} catch { return }
}
$deadline = (Get-Date).AddSeconds(30)
do {
	$program = Get-DesktopProgram
	if ($program) { break }
	Start-Sleep -Milliseconds 500
} while ((Get-Date) -lt $deadline)
# A Remote Desktop login of another user disconnects this session: the desktop
# program still runs, but no window gets input or is drawn. The connect state
# from the WTS API (0: active) does not depend on the system language, and a
# locked session is still active (this check does not see a lock).
Add-Type -Namespace Hostel -Name Wts -MemberDefinition @'
[DllImport("wtsapi32.dll", SetLastError = true)]
static extern bool WTSQuerySessionInformation(IntPtr server, int session, int infoClass, out IntPtr buffer, out int bytes);
[DllImport("wtsapi32.dll")]
static extern void WTSFreeMemory(IntPtr memory);
[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
struct Session {
	public int ExecEnvId, State, Id;
	public string Name, Host, User, Domain, Farm;
}
[DllImport("wtsapi32.dll", CharSet = CharSet.Unicode)]
static extern bool WTSEnumerateSessionsEx(IntPtr server, ref int level, int filter, out IntPtr sessions, out int count);
[DllImport("wtsapi32.dll", CharSet = CharSet.Unicode)]
static extern bool WTSFreeMemoryEx(int type, IntPtr sessions, int count);
public static string UserState(string domain, string user) {
	IntPtr sessions; int count, level = 1;
	if (!WTSEnumerateSessionsEx(IntPtr.Zero, ref level, 0, out sessions, out count)) return "unknown";
	try {
		string result = "absent";
		for (int i = 0; i < count; i++) {
			IntPtr ptr = IntPtr.Add(sessions, i * Marshal.SizeOf(typeof(Session)));
			Session s = (Session)Marshal.PtrToStructure(ptr, typeof(Session));
			if (s.Id == 0 || !String.Equals(s.User, user, StringComparison.OrdinalIgnoreCase) ||
			    !String.Equals(s.Domain, domain, StringComparison.OrdinalIgnoreCase)) continue;
			if (s.State == 0) return "active";
			result = s.State == 4 ? "disconnected" : "unknown";
		}
		return result;
	} finally { WTSFreeMemoryEx(2, sessions, count); }
}
public static int ConnectState(int session) {
	IntPtr buffer; int bytes;
	if (!WTSQuerySessionInformation(IntPtr.Zero, session, 8, out buffer, out bytes)) { return -1; }
	int state = System.Runtime.InteropServices.Marshal.ReadInt32(buffer);
	WTSFreeMemory(buffer);
	return state;
}
'@
function Get-DesktopFailure($state, $running, $reachable) {
	if ($state -eq 'disconnected') {
		return "desktop session disconnected: reconnect the machine user to the console"
	}
	if (!$running -and $state -eq 'absent') {
		return "no desktop sign-in for the machine user: check automatic sign-in and the Hostel desktop task"
	}
	if ($running -or $reachable) {
		return "cannot verify the desktop listener: check desktop.json, netstat.exe and the Hostel desktop task"
	}
	if ($state -eq 'active') {
		return "desktop process missing: start the Hostel desktop task for the signed-in machine user"
	}
	return "cannot verify desktop sign-in: run query user and check the Hostel desktop task"
}

if (!$program) {
	$state = [Hostel.Wts]::UserState([Environment]::UserDomainName, [Environment]::UserName)
	# The helper running this check can also be an interactive hostel.exe.
	$running = $false
	if ($script:desktopPID -gt 0) {
		try {
			$server = Get-Process -Id $script:desktopPID -ErrorAction Stop
			$running = $server.SessionId -gt 0 -and $server.Path -eq $exe -and
				$server.StartTime.ToUniversalTime() -le (Get-Item $file).LastWriteTimeUtc
		} catch { $running = $false }
	}
	[Console]::Error.WriteLine((Get-DesktopFailure $state $running $script:listenerReachable))
	exit 1
}
$session = $program.SessionId
if ($session -eq 0) {
	[Console]::Error.WriteLine("desktop process runs in session 0: run the Hostel desktop task only when the user is signed in")
	exit 1
}
$state = [Hostel.Wts]::ConnectState($session)
if ($state -eq 4) {
	[Console]::Error.WriteLine("desktop session $session disconnected: reconnect the machine user to the console")
	exit 1
}
if ($state -ne 0) {
	[Console]::Error.WriteLine("cannot confirm that desktop session $session is active: run query user and check the Hostel desktop task")
	exit 1
}

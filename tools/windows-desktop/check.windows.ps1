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
	try {
		$f = Get-Item $file -ErrorAction Stop
		if ($f.LastWriteTimeUtc -lt (Get-Item $exe).LastWriteTimeUtc) { return }
		$addr = (Get-Content $file -Raw | ConvertFrom-Json).addr
		if ($addr -notmatch '^127\.0\.0\.1:[0-9]+$') { return }
		$port = [int]($addr.Split(':')[1])
		$c = New-Object Net.Sockets.TcpClient
		try {
			if (-not $c.ConnectAsync('127.0.0.1', $port).Wait(1000)) { return }
		} finally { $c.Dispose() }
		# A disconnected session can still have its own copy of the program.
		$listener = Get-NetTCPConnection -State Listen -LocalAddress 127.0.0.1 -LocalPort $port -ErrorAction Stop
		$program = Get-Process -Id $listener.OwningProcess -ErrorAction Stop
		if ($program.Path -eq $exe) { return $program }
	} catch { return }
}
$deadline = (Get-Date).AddSeconds(30)
do {
	$program = Get-DesktopProgram
	if ($program) { break }
	Start-Sleep -Milliseconds 500
} while ((Get-Date) -lt $deadline)
if (-not $program -or $program.SessionId -eq 0) {
	[Console]::Error.WriteLine("cannot verify the desktop listener: sign in the desktop user, check the Hostel desktop task and access to Get-NetTCPConnection")
	exit 1
}
$session = $program.SessionId
# A Remote Desktop login of another user disconnects this session: the desktop
# program still runs, but no window gets input or is drawn. The connect state
# from the WTS API (0: active) does not depend on the system language, and a
# locked session is still active (this check does not see a lock).
Add-Type -Namespace Hostel -Name Wts -MemberDefinition @'
[DllImport("wtsapi32.dll", SetLastError = true)]
static extern bool WTSQuerySessionInformation(IntPtr server, int session, int infoClass, out IntPtr buffer, out int bytes);
[DllImport("wtsapi32.dll")]
static extern void WTSFreeMemory(IntPtr memory);
public static int ConnectState(int session) {
	IntPtr buffer; int bytes;
	if (!WTSQuerySessionInformation(IntPtr.Zero, session, 8, out buffer, out bytes)) { return -1; }
	int state = System.Runtime.InteropServices.Marshal.ReadInt32(buffer);
	WTSFreeMemory(buffer);
	return state;
}
'@
if ([Hostel.Wts]::ConnectState($session) -ne 0) {
	[Console]::Error.WriteLine("the desktop session $session is not active (for example disconnected by a Remote Desktop login): restart the machine (machine-setup.md, section 4.4)")
	exit 1
}

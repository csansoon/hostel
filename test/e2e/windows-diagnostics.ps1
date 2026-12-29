# Supply only the external Defender records. Run the same script as the SSH probe.
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot)
$helper = 'C:\Users\hostel\hostel\bin\hostel.exe'
$staging = 'C:\Users\hostel\hostel\bin\.upload\hostel.exe'
$age = 1
function Get-MpThreatDetection { $record }
function Assert-Detection($expected) {
	$result = & (Join-Path $repo 'internal/machineops/defender.ps1')
	if ("$result" -cne $expected) { throw "Unexpected Defender result, expected '$expected'" }
}
$record = [pscustomobject]@{
	ActionSuccess = $true
	CleaningActionID = 2
	InitialDetectionTime = (Get-Date).AddSeconds(-3)
	Resources = @('file:_other', "file:_$helper")
}
Assert-Detection 'quarantine'
$record.Resources = @("file:_$staging")
Assert-Detection 'quarantine'
$record.Resources = @("file:_$helper.old")
Assert-Detection ''
$record.Resources = @("file:_$helper")
$record.ActionSuccess = $false
Assert-Detection ''
$record.ActionSuccess = $true
$record.CleaningActionID = 3
Assert-Detection ''
$record.CleaningActionID = 2
$record.InitialDetectionTime = (Get-Date).AddHours(-1)
Assert-Detection ''

# Windows PowerShell can prepend a byte order mark to piped JSON.
function Invoke-DesktopStep([string]$step) {
	$process = New-Object System.Diagnostics.Process
	$process.StartInfo.FileName = $exe
	$process.StartInfo.Arguments = "helper run-script windows-desktop $step"
	$process.StartInfo.UseShellExecute = $false
	$process.StartInfo.RedirectStandardInput = $true
	$process.StartInfo.RedirectStandardOutput = $true
	try {
		[void]$process.Start()
		$output = $process.StandardOutput.ReadToEndAsync()
		$inputStream = $process.StandardInput.BaseStream
		$request = [Text.Encoding]::ASCII.GetBytes('{"timeout_seconds":60}')
		$inputStream.Write($request, 0, $request.Length)
		$inputStream.Close()
		if (!$process.WaitForExit(90000)) {
			$process.Kill()
			throw "Desktop $step exceeded 90 seconds"
		}
		$response = $output.GetAwaiter().GetResult() | ConvertFrom-Json
		if ($process.ExitCode -or !$response -or $response.missing -or $response.timed_out) {
			throw "Desktop $step failed: exit=$($process.ExitCode) missing=$($response.missing) timeout=$($response.timed_out) error=$($response.error)"
		}
		return $response
	} finally {
		$process.Dispose()
	}
}

# A CI machine cannot sign out or disconnect its own session. Exercise the
# decision table without running the script's desktop probe.
$check = Join-Path $repo 'tools/windows-desktop/check.windows.ps1'
$tree = [System.Management.Automation.Language.Parser]::ParseFile($check, [ref]$null, [ref]$null)
$function = $tree.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-DesktopFailure' }, $false)
. ([scriptblock]::Create($function.Extent.Text))
foreach ($case in @(
	@('absent', 0, $true, 'no desktop sign-in'),
	@('disconnected', 1, $true, 'desktop session disconnected'),
	@('active', 0, $false, 'desktop process missing'),
	@('active', 1, $false, 'cannot verify the desktop listener'),
	@('active', 0, $true, 'cannot verify the desktop listener'),
	@('unknown', 0, $false, 'cannot verify desktop sign-in')
)) {
	$message = Get-DesktopFailure $case[0] $case[1] $case[2]
	if (!$message.StartsWith($case[3])) { throw "Wrong desktop diagnosis: $message" }
}

if ($env:OS -ne 'Windows_NT') { return }
$root = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$bin = Join-Path $root 'bin'
$tools = Join-Path $root 'tools'
$exe = Join-Path $bin 'hostel.exe'
try {
	New-Item -ItemType Directory -Path $bin,$tools | Out-Null
	Copy-Item (Join-Path $repo 'tools/windows-desktop') (Join-Path $tools 'windows-desktop') -Recurse
	go build -o $exe ./cmd/hostel
	if ($LASTEXITCODE) { throw 'Build failed' }
	$failed = Invoke-DesktopStep check
	if ($failed.exit_code -ne 1 -or $failed.output_tail -notmatch 'Hostel desktop task') { throw 'Missing desktop did not report the task' }
	$start = Invoke-DesktopStep 'start --room a'
	if ($start.exit_code -ne 1 -or $start.output_tail -notmatch 'Hostel desktop task' -or
		(Test-Path (Join-Path $root 'rooms/a/desktop-packages'))) { throw 'Lease start continued without the desktop' }
	if ((Get-Process -Id $PID).SessionId -eq 0) {
		Write-Warning 'No interactive session on this runner. Use TestSmokeWindowsDesktop for the active desktop case.'
	} else {
		# A reachable socket owned by PowerShell must not pass as the desktop.
		$listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
		$addressFile = Join-Path $root 'desktop.json'
		try {
			$listener.Start()
			@{ addr = $listener.LocalEndpoint.ToString(); pid = $PID } | ConvertTo-Json | Set-Content $addressFile
			$wrong = Invoke-DesktopStep check
			if ($wrong.exit_code -ne 1 -or $wrong.output_tail -notmatch 'cannot verify the desktop listener') {
				throw "Wrong listener diagnosis: $($wrong.output_tail)"
			}
		} finally {
			$listener.Stop()
		}
		# Leave desktop.json after the listener stops, as after a crash.
		$stale = Invoke-DesktopStep check
		if ($stale.exit_code -ne 1 -or $stale.output_tail -notmatch 'desktop process missing') {
			throw "Stale desktop address hid a missing process: $($stale.output_tail)"
		}
		Remove-Item $addressFile
		$desktop = Start-Process $exe -ArgumentList 'helper desktop serve' -PassThru
		try {
			$ready = Invoke-DesktopStep check
			if ((Get-Content $addressFile -Raw | ConvertFrom-Json).pid -ne $desktop.Id) {
				throw 'Desktop did not publish its own process ID'
			}
			if ($ready.exit_code -ne 0 -or $ready.last_line) { throw "Unexpected desktop check result: $($ready.output_tail)" }
		} finally {
			if (!$desktop.HasExited) { $desktop.Kill(); $desktop.WaitForExit(5000) | Out-Null }
		}
	}
} finally {
	if (Test-Path $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}

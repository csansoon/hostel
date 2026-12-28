# Supply only the external Defender records. Run the same script as the SSH probe.
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot)
$helper = 'C:\Users\hostel\hostel\bin\hostel.exe'
$staging = 'C:\Users\hostel\hostel\bin\.upload\hostel.exe'
$age = 30
function Get-MpThreatDetection { $record }
function Assert-Detection($expected) {
	$result = & (Join-Path $repo 'internal/machineops/defender.ps1')
	if ("$result" -cne $expected) { throw "Unexpected Defender result, expected '$expected'" }
}
$record = [pscustomobject]@{
	ActionSuccess = $true
	CleaningActionID = 2
	InitialDetectionTime = Get-Date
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

if ($env:OS -ne 'Windows_NT') { return }
$root = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$bin = Join-Path $root 'bin'
$tools = Join-Path $root 'tools'
$exe = Join-Path $bin 'hostel.exe'
try {
	New-Item -ItemType Directory $bin,$tools | Out-Null
	Copy-Item (Join-Path $repo 'tools/windows-desktop') $tools -Recurse
	go build -o $exe ./cmd/hostel
	if ($LASTEXITCODE) { throw 'Build failed' }
	function Check-Desktop {
		$response = '{"timeout_seconds":60}' | & $exe helper run-script windows-desktop check | ConvertFrom-Json
		if ($LASTEXITCODE -or !$response -or $response.missing -or $response.timed_out) { throw 'Desktop check did not run' }
		return $response
	}
	$failed = Check-Desktop
	if ($failed.exit_code -ne 1 -or $failed.output_tail -notmatch 'Hostel desktop task') { throw 'Missing desktop did not report the task' }
	if ((Get-Process -Id $PID).SessionId -ne 0) {
		$desktop = Start-Process $exe -ArgumentList 'helper desktop serve' -PassThru
		try {
			$ready = Check-Desktop
			if ($ready.exit_code -ne 0 -or $ready.last_line) { throw "Unexpected desktop check result: $($ready.output_tail)" }
		} finally {
			if (!$desktop.HasExited) { $desktop.Kill(); $desktop.WaitForExit(5000) | Out-Null }
		}
	}
} finally {
	if (Test-Path $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}

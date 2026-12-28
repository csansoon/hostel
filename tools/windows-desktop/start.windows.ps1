# A dot-sourced script can exit without stopping its caller.
$LASTEXITCODE = 0
. (Join-Path $PSScriptRoot 'check.windows.ps1')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
# Only a lease that asked for windows-desktop runs this, and that lease holds
# the whole machine. Stop removes what the lease added: the packages of the
# machine user (with their app data), and the processes of the desktop session.
$packages = @(Get-AppxPackage | ForEach-Object { $_.PackageFamilyName })
Set-Content -Encoding utf8 -Path (Join-Path $env:HOSTEL_ROOM_DIR 'desktop-packages') -Value $packages
# A process can end during the loop; then StartTime throws.
$procs = @(Get-Process | Where-Object SessionId -eq $session | ForEach-Object {
	try { "$($_.Id) $($_.StartTime.Ticks)" } catch {}
})
Set-Content -Encoding utf8 -Path (Join-Path $env:HOSTEL_ROOM_DIR 'desktop-processes') -Value (@("session $session") + $procs)

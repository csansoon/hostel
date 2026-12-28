$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
# Include the 10-second SSH and PowerShell startup budget.
$since = (Get-Date).AddSeconds(-$age - 10)
try {
	foreach ($d in Get-MpThreatDetection -ErrorAction Stop) {
		# Defender action 2 is quarantine. Never return raw detection records.
		if ($d.ActionSuccess -and $d.CleaningActionID -eq 2 -and $d.InitialDetectionTime -ge $since -and
			($d.Resources -contains "file:_$helper" -or $d.Resources -contains "file:_$staging")) {
			Write-Output 'quarantine'
			break
		}
	}
} catch {
	# The machine user may not have access to Defender history.
	exit 1
}

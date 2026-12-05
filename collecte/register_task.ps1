# =============================================================
# register_task.ps1
# Registers the Windows scheduled task "STIB vehicle collection",
# which runs collecte\run_collect.bat every 15 minutes.
#
# Run ONCE, in PowerShell opened "as administrator", from the repo root:
#   powershell -ExecutionPolicy Bypass -File collecte\register_task.ps1
#
# The task runs in the background (no window), even when you are
# logged off, as long as the computer is on and awake.
# Running the script again replaces the existing task.
# =============================================================

$TaskName = "STIB vehicle collection"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$BatFile  = Join-Path $PSScriptRoot "run_collect.bat"

if (-not (Test-Path $BatFile)) {
    throw "run_collect.bat not found in $PSScriptRoot"
}

# First run at the next quarter hour (hh:00, hh:15, hh:30 or hh:45)
$now   = Get-Date
$start = $now.Date.AddHours($now.Hour).AddMinutes(([math]::Floor($now.Minute / 15) + 1) * 15)

$action = New-ScheduledTaskAction -Execute "cmd.exe" -Argument "/c `"$BatFile`"" -WorkingDirectory $RepoRoot

# Repeat every 15 minutes, with no end date
$trigger = New-ScheduledTaskTrigger -Once -At $start -RepetitionInterval (New-TimeSpan -Minutes 15)

$settings = New-ScheduledTaskSettingsSet `
    -StartWhenAvailable `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 5) `
    -MultipleInstances IgnoreNew

# S4U = "run whether the user is logged on or not", without storing a password
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType S4U -RunLevel Limited

Register-ScheduledTask `
    -TaskName $TaskName `
    -Description "Brussels Mobility Dashboard: one STIB vehicle positions snapshot every 15 minutes (log: logs\collect.log)" `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Principal $principal `
    -Force | Out-Null

Write-Host "Task '$TaskName' registered. First run: $start"
Write-Host "Log file: $(Join-Path $RepoRoot 'logs\collect.log')"

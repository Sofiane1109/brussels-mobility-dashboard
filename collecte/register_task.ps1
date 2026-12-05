# =============================================================
# register_task.ps1
# Registers the Windows scheduled task "STIB vehicle collection",
# which runs collecte\run_collect.bat every 15 minutes.
#
# Run ONCE, in a normal PowerShell (no administrator needed), from the repo root:
#   powershell -ExecutionPolicy Bypass -File collecte\register_task.ps1
#
# The task runs in the background (no window) while you are logged
# on to Windows and the computer is awake.
# Running the script again replaces the existing task.
# =============================================================

# Stop at the first error instead of printing a false success message
$ErrorActionPreference = "Stop"

$TaskName = "STIB vehicle collection"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$BatFile  = Join-Path $PSScriptRoot "run_collect.bat"

if (-not (Test-Path $BatFile)) {
    throw "run_collect.bat not found in $PSScriptRoot"
}

# First run at the next quarter hour (hh:00, hh:15, hh:30 or hh:45)
$now   = Get-Date
$start = $now.Date.AddHours($now.Hour).AddMinutes(([math]::Floor($now.Minute / 15) + 1) * 15)

# "conhost --headless" runs the batch file without opening a console window
$action = New-ScheduledTaskAction -Execute "conhost.exe" -Argument "--headless cmd.exe /c `"$BatFile`"" -WorkingDirectory $RepoRoot

# Repeat every 15 minutes, with no end date
$trigger = New-ScheduledTaskTrigger -Once -At $start -RepetitionInterval (New-TimeSpan -Minutes 15)

$settings = New-ScheduledTaskSettingsSet `
    -StartWhenAvailable `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 5) `
    -MultipleInstances IgnoreNew

# Interactive = runs only while you are logged on, needs no special rights
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited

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

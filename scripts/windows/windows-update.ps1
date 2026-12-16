<#
    Install Windows Updates as SYSTEM via a scheduled task, and wait for the
    result. Run by a Packer powershell provisioner, followed by a
    windows-restart, before Salt provisioning.

    windows-setup.ps1 installs updates at first logon; this second pass picks
    up anything that only became applicable once those completed (e.g. a
    servicing stack or .NET update that depends on the cumulative update).
    Skipped when SKIPWINDOWSUPDATE=true (from the skip_windows_update
    variable).

    The Windows Update Agent rejects download / install calls made from a
    remote (WinRM) logon session with E_ACCESSDENIED (0x80070005). A scheduled
    task running as SYSTEM is a local session, so it is allowed.

    Installing updates can restart services or the network and drop the WinRM
    connection this script waits on. The task itself carries on regardless,
    and the provisioner's max_retries runs this script again: if the task is
    still running, the script waits for it rather than starting another.

    Installs software updates from Microsoft Update (as windows-setup.ps1
    does) excluding drivers, and does not reboot. Exits with the task's result
    so that Packer reports a failure.

    Name:         scripts/windows/windows-update.ps1
    Author:       Michael Poore (@mpoore)
    URL:          https://github.com/mpoore/packer
#>

$ErrorActionPreference = 'Stop'

if ($env:SKIPWINDOWSUPDATE -in @('true', '1', 'yes')) {
    Write-Output "Skipping Windows Update (SKIPWINDOWSUPDATE=$env:SKIPWINDOWSUPDATE)."
    exit 0
}

$taskName = 'PackerWindowsUpdate'
$logFile  = 'C:\Windows\Temp\packer-windows-update.log'
$timeout  = New-TimeSpan -Hours 2

# Script run by the scheduled task (as SYSTEM)
$taskScript = @'
$ErrorActionPreference = 'Stop'
$logFile = '__LOGFILE__'
try {
    if (-not (Get-Module -ListAvailable -Name PSWindowsUpdate)) {
        Install-PackageProvider -Name NuGet -Force | Out-Null
        Install-Module -Name PSWindowsUpdate -Scope AllUsers -Force -Confirm:$false
    }
    Import-Module PSWindowsUpdate
    Install-WindowsUpdate -MicrosoftUpdate -NotCategory 'Drivers' -AcceptAll -IgnoreReboot -IgnoreUserInput -Verbose *>&1 |
        Out-File -FilePath $logFile -Encoding utf8
    exit 0
}
catch {
    "ERROR: $($_ | Out-String)" | Out-File -FilePath $logFile -Append -Encoding utf8
    exit 1
}
'@ -replace '__LOGFILE__', $logFile

$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($taskScript))

$existing = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue

if ($existing -and $existing.State -eq 'Running') {
    # A previous attempt lost its WinRM connection while the task carried on:
    # wait for that run instead of starting another
    $started = ($existing | Get-ScheduledTaskInfo).LastRunTime
    Write-Output "Scheduled task '$taskName' is already running (started $started); waiting for it to finish."
}
else {
    Remove-Item -Path $logFile -Force -ErrorAction SilentlyContinue

    $action    = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand $encoded"
    $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    $settings  = New-ScheduledTaskSettingsSet -ExecutionTimeLimit $timeout -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

    # -Force replaces any finished task left by an earlier run, resetting its
    # run history
    Register-ScheduledTask -TaskName $taskName -Action $action -Principal $principal -Settings $settings -Force | Out-Null

    $started = Get-Date
    Start-ScheduledTask -TaskName $taskName
    Write-Output "Started scheduled task '$taskName' to install Windows Updates as SYSTEM."
}

$exitCode = 1
try {

    # Wait until the task has run (LastRunTime moves past the start time) and
    # is no longer running. A newly registered task's LastRunTime is in 1999.
    $deadline = $started + $timeout + (New-TimeSpan -Minutes 5)
    do {
        Start-Sleep -Seconds 15
        $task = Get-ScheduledTask -TaskName $taskName
        $info = $task | Get-ScheduledTaskInfo
        $finished = ($task.State -ne 'Running') -and ($info.LastRunTime -ge $started.AddMinutes(-1))
    } until ($finished -or (Get-Date) -gt $deadline)

    if (-not $finished) {
        Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
        Write-Output "Timed out after $timeout waiting for Windows Updates to install."
    }
    else {
        $exitCode = [int]$info.LastTaskResult
        Write-Output "Scheduled task finished with result $exitCode."
    }

    if (Test-Path -Path $logFile) {
        Get-Content -Path $logFile | Write-Output
    }
}
finally {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
}

exit $exitCode

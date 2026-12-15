<#
    Install Windows Updates as SYSTEM via a scheduled task, and wait for the
    result. Called by salt/states/windows/updates/init.sls.

    The Windows Update Agent rejects download / install calls made from a
    remote (WinRM) logon session with E_ACCESSDENIED (0x80070005). A scheduled
    task running as SYSTEM is a local session, so it is allowed.

    Installs software updates from Microsoft Update (as windows-setup.ps1
    does) excluding drivers, and does not reboot. Exits with the task's result
    so that Salt reports a failure.

    Name:         salt/states/windows/updates/windows-update.ps1
    Author:       Michael Poore (@mpoore)
    URL:          https://github.com/mpoore/packer
#>

$ErrorActionPreference = 'Stop'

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

Remove-Item -Path $logFile -Force -ErrorAction SilentlyContinue

$action    = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand $encoded"
$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
$settings  = New-ScheduledTaskSettingsSet -ExecutionTimeLimit $timeout -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

# -Force replaces any task left by an earlier run, resetting its run history
Register-ScheduledTask -TaskName $taskName -Action $action -Principal $principal -Settings $settings -Force | Out-Null

$exitCode = 1
try {
    $started = Get-Date
    Start-ScheduledTask -TaskName $taskName
    Write-Output "Started scheduled task '$taskName' to install Windows Updates as SYSTEM."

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

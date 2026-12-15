<#
    Basic configuration of vanilla Windows Server installation
    to progress Packer.io builds.

    - Switch network to Private (required for WinRM)
    - Install Windows Updates silently (no reboot; Packer restarts the VM
      with the windows-restart provisioner before Salt runs)
    - Install the Salt Minion
    - Configure WinRM for remote management
    - Allow WinRM in Windows Firewall

    Name:         scripts/windows/windows-setup.ps1
    Author:       Michael Poore (@mpoore)
    URL:          https://github.com/mpoore/packer

#>

param(
    [string]$SaltVersion = '',
    [switch]$SkipWindowsUpdate
)

$ErrorActionPreference = "Stop"

### --- Logging --- ###
$LogFile = "C:\Windows\Temp\packer-windows-setup.log"

function Write-Log {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [ValidateSet("INFO", "WARNING", "ERROR")]
        [string]$Level = "INFO"
    )
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$timestamp] [$Level] $Message"

    Add-Content -Path $LogFile -Value $line

    switch ($Level) {
        "ERROR"   { Write-Host $line -ForegroundColor Red }
        "WARNING" { Write-Host $line -ForegroundColor Yellow }
        default   { Write-Host $line }
    }
}

function Write-LogException {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Context,

        [Parameter(Mandatory = $true)]
        $ErrorRecord
    )
    $position = ($ErrorRecord.InvocationInfo.PositionMessage -replace "`r?`n", " ").Trim()
    Write-Log -Level ERROR "$Context : $($ErrorRecord.Exception.Message) [$position]"
}

function Wait-ForNetworkProfile {
    param(
        [int]$MaxAttempts = 18,
        [int]$DelaySeconds = 10
    )

    for ($attempt = 1; $attempt -le $MaxAttempts; $attempt++) {
        try {
            $profiles = @(Get-NetConnectionProfile -ErrorAction Stop)
        }
        catch {
            Write-LogException -Context "Get-NetConnectionProfile failed (attempt $attempt of $MaxAttempts)" -ErrorRecord $_
            Start-Sleep -Seconds $DelaySeconds
            continue
        }

        $identifying = $profiles | Where-Object { $_.Name -eq "Identifying..." }
        if (-not $identifying) {
            return $profiles
        }

        Write-Log "Network still identifying... waiting $DelaySeconds seconds. (attempt $attempt of $MaxAttempts)"
        Start-Sleep -Seconds $DelaySeconds
    }

    Write-Log -Level WARNING "Timed out after $MaxAttempts attempts waiting for network profile(s) to finish identifying. Proceeding with current state."
    try {
        return @(Get-NetConnectionProfile -ErrorAction Stop)
    }
    catch {
        Write-LogException -Context "Final Get-NetConnectionProfile attempt failed" -ErrorRecord $_
        return @()
    }
}

try {
    Write-Log "===== windows-setup.ps1 started ====="

    ### --- Network Configuration --- ###
    Write-Log "Configuring network profile..."
    try {
        $profiles = Wait-ForNetworkProfile

        if (-not $profiles) {
            Write-Log -Level WARNING "No network profiles were returned. Skipping network category change."
        }

        foreach ($netProfile in $profiles) {
            try {
                Set-NetConnectionProfile -InterfaceIndex $netProfile.InterfaceIndex -NetworkCategory Private -ErrorAction Stop
                Write-Log "Network profile '$($netProfile.Name)' (interface $($netProfile.InterfaceIndex)) set to Private."
            }
            catch {
                Write-LogException -Context "Failed to set network profile '$($netProfile.Name)' (interface $($netProfile.InterfaceIndex)) to Private" -ErrorRecord $_
            }
        }
    }
    catch {
        Write-LogException -Context "Network profile configuration failed. Continuing build..." -ErrorRecord $_
    }

    ### --- Windows Update --- ###
    if ($SkipWindowsUpdate) {
        Write-Log "Skipping Windows Update (SkipWindowsUpdate switch set)."
    }
    else {
        Write-Log "Installing PSWindowsUpdate module..."
        try {
            Get-PackageProvider -Name nuget -Force | Out-Null
            Install-Module PSWindowsUpdate -Confirm:$false -Force
            Write-Log "Installing Windows Updates (online)..."
            Get-WindowsUpdate -MicrosoftUpdate -Install -IgnoreUserInput -AcceptAll -IgnoreReboot | Out-File -FilePath 'C:\windowsupdate.log' -Append
            Write-Log "Windows Updates installed. (Reboot pending; Packer restarts the VM before Salt provisioning)"
        }
        catch {
            Write-LogException -Context "Online Windows Update failed. Continuing build..." -ErrorRecord $_
        }
    }

    ### --- Salt Minion Installation --- ###
    $bootstrapUrl  = "https://raw.githubusercontent.com/saltstack/salt-bootstrap/develop/bootstrap-salt.ps1"
    $bootstrapPath = "C:\install\bootstrap-salt.ps1"
    $bootstrapArgs = ""

    try {
        if (-not (Test-Path -Path "C:\install")) {
            New-Item -Path "C:\install" -ItemType Directory -Force | Out-Null
        }

        try {
            Invoke-WebRequest -Uri $bootstrapUrl -OutFile $bootstrapPath -UseBasicParsing
            Write-Log "Downloaded bootstrap-salt.ps1 to $bootstrapPath"
        }
        catch {
            Write-LogException -Context "Failed to download bootstrap-salt.ps1" -ErrorRecord $_
            throw
        }

        try {
            Write-Log "Executing bootstrap-salt.ps1..."
            if ($SaltVersion) {
                Write-Log "Setting Salt version as: ${SaltVersion}"
                $bootstrapArgs += "${SaltVersion}"
            }
            powershell.exe -ExecutionPolicy Bypass -File $bootstrapPath $bootstrapArgs
            if ($LASTEXITCODE -ne 0) {
                throw "bootstrap-salt.ps1 exited with code $LASTEXITCODE"
            }
            Write-Log "Salt bootstrap script completed."
        }
        catch {
            Write-LogException -Context "Failed to execute bootstrap-salt.ps1" -ErrorRecord $_
            throw
        }
    }
    catch {
        Write-Log -Level ERROR "===== setup.ps1 terminated: Salt Minion installation failed ====="
        exit 1
    }

    ### --- WinRM Configuration --- ###
    Write-Log "Configuring WinRM..."
    try {
        winrm quickconfig -quiet
        winrm set winrm/config/service '@{AllowUnencrypted="true"}'
        winrm set winrm/config/service/auth '@{Basic="true"}'
        Write-Log "WinRM configuration completed."
    }
    catch {
        Write-LogException -Context "WinRM configuration failed. Continuing build..." -ErrorRecord $_
    }

    ### --- Firewall Rules --- ###
    Write-Log "Enabling Windows Remote Management in Firewall..."
    try {
        netsh advfirewall firewall set rule group="Windows Remote Administration" new enable=yes
        netsh advfirewall firewall set rule name="Windows Remote Management (HTTP-In)" new enable=yes action=allow
        Write-Log "Firewall rules applied."
    }
    catch {
        Write-LogException -Context "Failed to configure firewall rules. Continuing build..." -ErrorRecord $_
    }

    Write-Log "===== windows-setup.ps1 completed successfully ====="
}
catch {
    Write-LogException -Context "FATAL: unhandled error in windows-setup.ps1" -ErrorRecord $_
    Write-Log -Level ERROR "===== windows-setup.ps1 terminated with errors ====="
    exit 1
}
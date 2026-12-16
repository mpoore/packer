# ----------------------------------------------------------------------------
# Name:         salt/states/windows/cleanup.sls
# Description:  Salt state file for Packer provisioning to cleanup OS
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
# NOTE: Machine identity (SID, hostname) is not reset here; on Windows that is
# done by sysprep, which vSphere guest customization runs when cloning.

# Remove build artefacts and logs left by windows-setup.ps1
cleanup_files_exact:
  file.absent:
    - names:
      - C:\install
      - C:\windowsupdate.log
    - order: last

# Remove PowerShell history for all profiles (equivalent of .bash_history)
cleanup_powershell_history:
  cmd.run:
    - name: >-
        Remove-Item -Path 'C:\Users\*\AppData\Roaming\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt'
        -Force -ErrorAction SilentlyContinue; exit 0
    - shell: powershell
    - order: last

# Empty temp folders, keeping the Packer Salt provisioner's staging folders
# (C:\Windows\Temp\packer-provisioner-salt*), which are still in use. Files
# locked by running processes are skipped.
cleanup_temp_files:
  cmd.run:
    - name: >-
        Get-ChildItem -Path "$env:SystemRoot\Temp", "$env:TEMP" -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notlike 'packer-provisioner-salt*' } |
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue; exit 0
    - shell: powershell
    - order: last

# Reduce the size of the component store after updates. Best-effort: it can
# report pending operations while updates await the shutdown reboot.
# Skipped on Windows Server 2019, where it takes 45+ minutes per build.
{%- set component_cleanup = '2019' not in grains.get('osrelease', '') %}
{%- if component_cleanup %}
cleanup_component_store:
  cmd.run:
    - name: dism.exe /Online /Cleanup-Image /StartComponentCleanup /Quiet; exit 0
    - shell: powershell
    - order: last
{%- endif %}

cleanup_dns_cache:
  cmd.run:
    - name: ipconfig.exe /flushdns
    - order: last

# Clear all event logs (equivalent of truncating /var/log/*). Runs after the
# other cleanup steps so their entries are cleared too. Some logs (analytic /
# debug channels) cannot be cleared and are skipped.
cleanup_event_logs:
  cmd.run:
    - name: >-
        wevtutil.exe el | ForEach-Object { wevtutil.exe cl "$_" 2>$null }; exit 0
    - shell: powershell
    - require:
      - file: cleanup_files_exact
      - cmd: cleanup_powershell_history
      - cmd: cleanup_temp_files
{%- if component_cleanup %}
      - cmd: cleanup_component_store
{%- endif %}
      - cmd: cleanup_dns_cache
    - order: last
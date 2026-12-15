# ----------------------------------------------------------------------------
# Name:         salt/states/windows/updates/init.sls
# Description:  Salt state file for Packer provisioning to apply updates
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
# windows-setup.ps1 installs updates at first logon without rebooting; Packer's
# windows-restart provisioner then restarts the VM before Salt runs. This pass
# picks up anything that only became applicable once those updates completed
# (e.g. a servicing stack or .NET update that depends on the cumulative update).
# It is skipped when SKIPWINDOWSUPDATE=true (from the skip_windows_update
# variable).
#
# Salt's wua.uptodate state cannot be used here: Packer runs salt-call over
# WinRM, and the Windows Update Agent refuses download / install requests from
# a remote logon session (E_ACCESSDENIED, 0x80070005). windows-update.ps1
# instead runs PSWindowsUpdate as SYSTEM in a scheduled task and waits for it.
{% set skip_updates = salt['environ.get']('SKIPWINDOWSUPDATE', 'false') | lower in ['true', '1', 'yes'] %}

{% if not skip_updates %}
windows_updates:
  cmd.script:
    - source: salt://updates/windows-update.ps1
    - shell: powershell
    - order: 1
{% endif %}

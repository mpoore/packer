# ----------------------------------------------------------------------------
# Name:         salt/states/windows/hardening/firewall.sls
# Description:  Salt state file for Packer provisioning to configure Windows
#               Defender Firewall (CIS section 9)
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
# Inbound is default-deny; the WinRM rules enabled by windows-setup.ps1 and the
# RDP rules enabled by rdp.sls remain in place.

firewall_enable:
  win_firewall.enabled:
    - name: allprofiles

firewall_policy:
  cmd.run:
    - names:
      - netsh.exe advfirewall set allprofiles firewallpolicy blockinbound,allowoutbound
      - netsh.exe advfirewall set allprofiles logging maxfilesize 16384
      - netsh.exe advfirewall set allprofiles logging droppedconnections enable
      - netsh.exe advfirewall set allprofiles logging allowedconnections enable
    - require:
      - win_firewall: firewall_enable
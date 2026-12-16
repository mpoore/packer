# ----------------------------------------------------------------------------
# Name:         salt/states/windows/rdp.sls
# Description:  Salt state file for Packer provisioning to enable and harden
#               Remote Desktop
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
{% set ts_policy = 'HKLM\\SOFTWARE\\Policies\\Microsoft\\Windows NT\\Terminal Services' %}

# Allow RDP connections
rdp_enable:
  reg.present:
    - name: HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server
    - vname: fDenyTSConnections
    - vdata: 0
    - vtype: REG_DWORD

# Open the "Remote Desktop" firewall rule group (indirect name is locale-neutral)
rdp_firewall:
  cmd.run:
    - name: Enable-NetFirewallRule -Group '@FirewallAPI.dll,-28752'
    - shell: powershell
    - require:
      - reg: rdp_enable

# CIS 18.10.57.3.x - Remote Desktop Session Host
{% for vname, vdata in [
    ('UserAuthentication', 1),
    ('SecurityLayer', 2),
    ('MinEncryptionLevel', 3),
    ('fPromptForPassword', 1),
    ('fEncryptRPCTraffic', 1),
    ('fDisableCdm', 1),
    ('DeleteTempDirsOnExit', 1),
] %}
rdp_policy_{{ vname }}:
  reg.present:
    - name: {{ ts_policy }}
    - vname: {{ vname }}
    - vdata: {{ vdata }}
    - vtype: REG_DWORD
{% endfor %}
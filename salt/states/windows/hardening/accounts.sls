# ----------------------------------------------------------------------------
# Name:         salt/states/windows/hardening/accounts.sls
# Description:  Salt state file for Packer provisioning to apply account,
#               password and lockout policy (CIS section 1 / 2.3.1)
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
{% set secpol_inf = 'C:\\Windows\\Temp\\packer-cis-secpol.inf' %}
{% set secpol_sdb = 'C:\\Windows\\Temp\\packer-cis-secpol.sdb' %}

# Password complexity, aging and lockout. Age and length mirror the Linux
# pwquality / login.defs settings.
cis_security_policy_template:
  file.managed:
    - name: {{ secpol_inf }}
    - contents: |
        [Unicode]
        Unicode=yes
        [Version]
        signature="$CHICAGO$"
        Revision=1
        [System Access]
        MinimumPasswordAge = 7
        MaximumPasswordAge = 90
        MinimumPasswordLength = 14
        PasswordComplexity = 1
        PasswordHistorySize = 24
        ClearTextPassword = 0
        LockoutBadCount = 5
        ResetLockoutCount = 15
        LockoutDuration = 15
        EnableGuestAccount = 0
        LSAAnonymousNameLookup = 0

cis_security_policy_apply:
  cmd.run:
    - name: secedit.exe /configure /db "{{ secpol_sdb }}" /cfg "{{ secpol_inf }}" /areas SECURITYPOLICY /quiet
    - onchanges:
      - file: cis_security_policy_template

# The 90 day maximum age would otherwise expire the build-time Administrator
# password on templates older than 90 days, breaking WinRM / guest
# customization of clones. Matched by RID 500 so a renamed account is found.
administrator_password_never_expires:
  cmd.run:
    - name: >-
        Get-LocalUser | Where-Object { $_.SID.Value -like 'S-1-5-*-500' } |
        Set-LocalUser -PasswordNeverExpires $true
    - shell: powershell
    - require:
      - cmd: cis_security_policy_apply
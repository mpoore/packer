# ----------------------------------------------------------------------------
# Name:         salt/states/windows/hardening/audit.sls
# Description:  Salt state file for Packer provisioning to configure advanced
#               audit policy and event logging (CIS section 17 / 18.10.26)
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------

# Force subcategory audit settings to override legacy category settings
cis_audit_force_subcategory:
  reg.present:
    - name: HKLM\SYSTEM\CurrentControlSet\Control\Lsa
    - vname: SCENoApplyLegacyAuditPolicy
    - vdata: 1
    - vtype: REG_DWORD

# Subcategories are set by GUID so they work on non-English images.
# (name, guid, success, failure)
{% set subcategories = [
    ('Credential Validation',            '{0CCE923F-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('Application Group Management',     '{0CCE9239-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('Security Group Management',        '{0CCE9237-69AE-11D9-BED3-505054503030}', 'enable', 'disable'),
    ('User Account Management',          '{0CCE9235-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('Plug and Play Events',             '{0CCE9248-69AE-11D9-BED3-505054503030}', 'enable', 'disable'),
    ('Process Creation',                 '{0CCE922B-69AE-11D9-BED3-505054503030}', 'enable', 'disable'),
    ('Account Lockout',                  '{0CCE9217-69AE-11D9-BED3-505054503030}', 'disable', 'enable'),
    ('Group Membership',                 '{0CCE9249-69AE-11D9-BED3-505054503030}', 'enable', 'disable'),
    ('Logoff',                           '{0CCE9216-69AE-11D9-BED3-505054503030}', 'enable', 'disable'),
    ('Logon',                            '{0CCE9215-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('Other Logon Logoff Events',        '{0CCE921C-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('Special Logon',                    '{0CCE921B-69AE-11D9-BED3-505054503030}', 'enable', 'disable'),
    ('File Share',                       '{0CCE9224-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('Other Object Access Events',       '{0CCE9227-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('Removable Storage',                '{0CCE9245-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('Audit Policy Change',              '{0CCE922F-69AE-11D9-BED3-505054503030}', 'enable', 'disable'),
    ('Authentication Policy Change',     '{0CCE9230-69AE-11D9-BED3-505054503030}', 'enable', 'disable'),
    ('Authorization Policy Change',      '{0CCE9231-69AE-11D9-BED3-505054503030}', 'enable', 'disable'),
    ('MPSSVC Rule Level Policy Change',  '{0CCE9232-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('Other Policy Change Events',       '{0CCE9234-69AE-11D9-BED3-505054503030}', 'disable', 'enable'),
    ('Sensitive Privilege Use',          '{0CCE9228-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('IPsec Driver',                     '{0CCE9213-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('Other System Events',              '{0CCE9214-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
    ('Security State Change',            '{0CCE9210-69AE-11D9-BED3-505054503030}', 'enable', 'disable'),
    ('Security System Extension',        '{0CCE9211-69AE-11D9-BED3-505054503030}', 'enable', 'disable'),
    ('System Integrity',                 '{0CCE9212-69AE-11D9-BED3-505054503030}', 'enable', 'enable'),
] %}

{% for name, guid, success, failure in subcategories %}
cis_audit_{{ name | lower | replace(' ', '_') }}:
  cmd.run:
    - name: auditpol.exe /set /subcategory:"{{ guid }}" /success:{{ success }} /failure:{{ failure }}
    - require:
      - reg: cis_audit_force_subcategory
{% endfor %}

# Include command line in process creation events (CIS 18.9.3.1)
cis_audit_process_cmdline:
  reg.present:
    - name: HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit
    - vname: ProcessCreationIncludeCmdLine_Enabled
    - vdata: 1
    - vtype: REG_DWORD

# PowerShell script block logging (CIS 18.10.87.1)
cis_powershell_scriptblock_logging:
  reg.present:
    - name: HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging
    - vname: EnableScriptBlockLogging
    - vdata: 1
    - vtype: REG_DWORD

# Event log maximum sizes in KB (CIS 18.10.26.x)
{% for log, size in [('Application', 32768), ('Security', 196608), ('Setup', 32768), ('System', 32768)] %}
cis_eventlog_{{ log | lower }}_size:
  reg.present:
    - name: HKLM\SOFTWARE\Policies\Microsoft\Windows\EventLog\{{ log }}
    - vname: MaxSize
    - vdata: {{ size }}
    - vtype: REG_DWORD
{% endfor %}
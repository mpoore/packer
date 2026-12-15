# ----------------------------------------------------------------------------
# Name:         salt/states/windows/hardening/system.sls
# Description:  Salt state file for Packer provisioning to harden UAC, logon,
#               AutoPlay, credential caching, removable storage and optional
#               features (CIS 2.3.7 / 2.3.17 / 18.x)
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
{% set system_policy = 'HKLM\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Policies\\System' %}
{% set explorer_policy = 'HKLM\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Policies\\Explorer' %}

# (id, key, value name, data)
# FilterAdministratorToken (CIS 2.3.17.1) is omitted; see hardening/init.sls.
{% set settings = [
    ('uac_enabled',                  system_policy, 'EnableLUA',                  1),
    ('uac_admin_consent_prompt',     system_policy, 'ConsentPromptBehaviorAdmin', 2),
    ('uac_user_auto_deny',           system_policy, 'ConsentPromptBehaviorUser',  0),
    ('uac_secure_desktop',           system_policy, 'PromptOnSecureDesktop',      1),
    ('uac_installer_detection',      system_policy, 'EnableInstallerDetection',   1),
    ('uac_secure_uia_paths',         system_policy, 'EnableSecureUIAPaths',       1),
    ('uac_virtualization',           system_policy, 'EnableVirtualization',       1),
    ('logon_require_cad',            system_policy, 'DisableCAD',                 0),
    ('logon_hide_last_user',         system_policy, 'DontDisplayLastUserName',    1),
    ('logon_inactivity_timeout',     system_policy, 'InactivityTimeoutSecs',      900),
    ('autorun_disabled',             explorer_policy, 'NoAutorun',                1),
    ('autoplay_all_drives_disabled', explorer_policy, 'NoDriveTypeAutoRun',       255),
    ('autoplay_non_volume_disabled', 'HKLM\\SOFTWARE\\Policies\\Microsoft\\Windows\\Explorer', 'NoAutoplayfornonVolume', 1),
    ('wdigest_no_cleartext',         'HKLM\\SYSTEM\\CurrentControlSet\\Control\\SecurityProviders\\WDigest', 'UseLogonCredential', 0),
] %}

{% for id, key, vname, vdata in settings %}
cis_{{ id }}:
  reg.present:
    - name: {{ key }}
    - vname: {{ vname }}
    - vdata: {{ vdata }}
    - vtype: REG_DWORD
{% endfor %}

# Disable USB storage devices (only where the driver is present)
disable_usb_storage:
  reg.present:
    - name: HKLM\SYSTEM\CurrentControlSet\Services\USBSTOR
    - vname: Start
    - vdata: 4
    - vtype: REG_DWORD
    - onlyif: reg.exe query "HKLM\SYSTEM\CurrentControlSet\Services\USBSTOR"

# Remove unnecessary / legacy features (no-op for any not installed)
remove_unwanted_features:
  win_servermanager.removed:
    - features:
      - FS-SMB1
      - PowerShell-v2
      - Telnet-Client
      - TFTP-Client
    - restart: False
# ----------------------------------------------------------------------------
# Name:         salt/states/windows/hardening/network.sls
# Description:  Salt state file for Packer provisioning to harden SMB, NTLM,
#               anonymous access and the TCP/IP stack (CIS 2.3.x / 18.4-18.6)
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
{% set services = 'HKLM\\SYSTEM\\CurrentControlSet\\Services' %}
{% set lsa = 'HKLM\\SYSTEM\\CurrentControlSet\\Control\\Lsa' %}

# (id, key, value name, data)
{% set settings = [
    ('smb1_server_disabled',        services ~ '\\LanmanServer\\Parameters',     'SMB1',                       0),
    ('smb_server_signing_required', services ~ '\\LanmanServer\\Parameters',     'RequireSecuritySignature',   1),
    ('smb_server_signing_enabled',  services ~ '\\LanmanServer\\Parameters',     'EnableSecuritySignature',    1),
    ('smb_server_null_sessions',    services ~ '\\LanmanServer\\Parameters',     'RestrictNullSessAccess',     1),
    ('smb_client_signing_required', services ~ '\\LanmanWorkstation\\Parameters', 'RequireSecuritySignature',  1),
    ('smb_client_signing_enabled',  services ~ '\\LanmanWorkstation\\Parameters', 'EnableSecuritySignature',   1),
    ('smb_client_no_plaintext',     services ~ '\\LanmanWorkstation\\Parameters', 'EnablePlainTextPassword',   0),
    ('lsa_restrict_anonymous_sam',  lsa,                                         'RestrictAnonymousSAM',       1),
    ('lsa_restrict_anonymous',      lsa,                                         'RestrictAnonymous',          1),
    ('lsa_everyone_no_anonymous',   lsa,                                         'EveryoneIncludesAnonymous',  0),
    ('lsa_no_lm_hash',              lsa,                                         'NoLMHash',                   1),
    ('lsa_ntlmv2_only',             lsa,                                         'LmCompatibilityLevel',       5),
    ('ntlm_min_client_sec',         lsa ~ '\\MSV1_0',                            'NTLMMinClientSec',           537395200),
    ('ntlm_min_server_sec',         lsa ~ '\\MSV1_0',                            'NTLMMinServerSec',           537395200),
    ('ipv4_no_source_routing',      services ~ '\\Tcpip\\Parameters',            'DisableIPSourceRouting',     2),
    ('ipv4_no_icmp_redirect',       services ~ '\\Tcpip\\Parameters',            'EnableICMPRedirect',         0),
    ('ipv6_no_source_routing',      services ~ '\\Tcpip6\\Parameters',           'DisableIPSourceRouting',     2),
    ('netbt_p_node',                services ~ '\\NetBT\\Parameters',            'NodeType',                   2),
    ('llmnr_disabled',              'HKLM\\SOFTWARE\\Policies\\Microsoft\\Windows NT\\DNSClient', 'EnableMulticast', 0),
] %}

{% for id, key, vname, vdata in settings %}
cis_{{ id }}:
  reg.present:
    - name: {{ key }}
    - vname: {{ vname }}
    - vdata: {{ vdata }}
    - vtype: REG_DWORD
{% endfor %}

# Disable NetBIOS over TCP/IP on every existing interface
# (NetbiosOptions: 0 = use DHCP setting, 1 = enabled, 2 = disabled)
disable_netbios_interfaces:
  cmd.run:
    - name: >-
        Get-ChildItem -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces' |
        ForEach-Object { Set-ItemProperty -Path $_.PSPath -Name NetbiosOptions -Value 2 -Type DWord }
    - shell: powershell

# Disable NetBIOS name resolution by policy (CIS 18.6.4.x "Configure NetBIOS
# settings"). Unlike the per-interface setting, this also covers adapters that
# are re-enumerated when guest customization runs sysprep on a clone.
# Honoured by Server 2025; older releases rely on the per-interface setting.
disable_netbios_policy:
  reg.present:
    - name: HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient
    - vname: EnableNetbios
    - vdata: 0
    - vtype: REG_DWORD

# Disable the SMBv1 client driver, where it is still present (CIS 18.4.2)
cis_smb1_client_driver_disabled:
  reg.present:
    - name: {{ services }}\mrxsmb10
    - vname: Start
    - vdata: 4
    - vtype: REG_DWORD
    - onlyif: reg.exe query "{{ services }}\mrxsmb10"
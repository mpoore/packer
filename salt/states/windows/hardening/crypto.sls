# ----------------------------------------------------------------------------
# Name:         salt/states/windows/hardening/crypto.sls
# Description:  Salt state file for Packer provisioning to disable legacy
#               SSL / TLS protocols in SCHANNEL
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
{% set protocols = 'HKLM\\SYSTEM\\CurrentControlSet\\Control\\SecurityProviders\\SCHANNEL\\Protocols' %}

{% for protocol in ['SSL 2.0', 'SSL 3.0', 'TLS 1.0', 'TLS 1.1'] %}
{% for role in ['Client', 'Server'] %}
{% set id = 'schannel_' ~ (protocol | lower | replace(' ', '_') | replace('.', '_')) ~ '_' ~ (role | lower) %}
{{ id }}_enabled:
  reg.present:
    - name: {{ protocols }}\{{ protocol }}\{{ role }}
    - vname: Enabled
    - vdata: 0
    - vtype: REG_DWORD

{{ id }}_disabled_by_default:
  reg.present:
    - name: {{ protocols }}\{{ protocol }}\{{ role }}
    - vname: DisabledByDefault
    - vdata: 1
    - vtype: REG_DWORD
{% endfor %}
{% endfor %}
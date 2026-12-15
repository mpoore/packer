# ----------------------------------------------------------------------------
# Name:         salt/states/windows/issue.sls
# Description:  Salt state file for Packer provisioning to configure the logon
#               legal notice (Windows equivalent of /etc/issue)
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
{% set caption = salt['pillar.get']('legal_notice_caption', '') %}
{% set text = salt['pillar.get']('legal_notice_text', '') %}

{% if caption and text %}
legal_notice_caption:
  reg.present:
    - name: HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System
    - vname: legalnoticecaption
    - vdata: {{ caption | yaml_dquote }}
    - vtype: REG_SZ

legal_notice_text:
  reg.present:
    - name: HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System
    - vname: legalnoticetext
    - vdata: {{ text | yaml_dquote }}
    - vtype: REG_SZ
{% endif %}
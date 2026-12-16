# ----------------------------------------------------------------------------
# Name:         salt/states/windows/certificates.sls
# Description:  Salt state file for Packer provisioning to configure trusted
#               SSL certificates
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
{% set root_urls = (salt['environ.get']('ROOTPEMFILES', '')).split(',') | map('trim') | select() | list %}
{% set issuing_urls = (salt['environ.get']('ISSUINGPEMFILES', '')).split(',') | map('trim') | select() | list %}
{% set cert_dir = 'C:\\Windows\\Temp\\packer-certificates' %}
{% set stores = [('root', root_urls, 'Root'), ('issuing', issuing_urls, 'CA')] %}

{% for kind, urls, store in stores %}
{% for url in urls %}
{{ kind }}-remote-{{ loop.index0 }}-cert:
  file.managed:
    - name: {{ cert_dir }}\{{ kind }}-remote-{{ loop.index0 }}.crt
    - source: {{ url }}
    - skip_verify: True
    - verify_ssl: False
    - makedirs: True

{{ kind }}-remote-{{ loop.index0 }}-import:
  cmd.run:
    - name: >-
        Import-Certificate -FilePath '{{ cert_dir }}\{{ kind }}-remote-{{ loop.index0 }}.crt'
        -CertStoreLocation 'Cert:\LocalMachine\{{ store }}' | Out-Null
    - shell: powershell
    - onchanges:
      - file: {{ kind }}-remote-{{ loop.index0 }}-cert
{% endfor %}
{% endfor %}
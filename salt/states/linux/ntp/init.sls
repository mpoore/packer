# ----------------------------------------------------------------------------
# Name:         salt/states/linux/ntp/init.sls
# Description:  Salt state file for Packer provisioning to configure NTP
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
{% set os_family = grains['os_family'] %}
{% set chrony_sources_dir = '/etc/chrony/sources.d' %}
{% set chrony_sources_file = 'timeservers.sources' %}

{% if os_family == 'Debian' %}
{% set chrony_conf_file = '/etc/chrony/chrony.conf' %}
{% set chrony_service = 'chrony' %}
{% else %}
{% set chrony_conf_file = '/etc/chrony.conf' %}
{% set chrony_service = 'chronyd' %}
{% endif %}

# Install Chrony
chrony_package:
  pkg.latest:
    - name: chrony
    - refresh: True

# Replace the OS default configuration (including any default pool / server
# and DHCP sourcedir entries) with the settings from the template
chrony_config:
  file.managed:
    - name: {{ chrony_conf_file }}
    - source: salt://ntp/chrony.conf.j2
    - template: jinja
    - context:
        chrony_sources_dir: {{ chrony_sources_dir }}
    - replace: True
    - require:
      - pkg: chrony_package

# Clear any default OS sources, leaving only the managed sources file
chrony_sources_dir:
  file.directory:
    - name: {{ chrony_sources_dir }}
    - makedirs: True
    - clean: True
    - exclude_pat: {{ chrony_sources_file }}
    - require:
      - pkg: chrony_package

chrony_sources:
  file.managed:
    - name: {{ chrony_sources_dir }}/{{ chrony_sources_file }}
    - source: salt://ntp/chrony.sources.j2
    - template: jinja
    - mode: '0644'
    - require:
      - file: chrony_sources_dir

chrony_service:
  service.running:
    - name: {{ chrony_service }}
    - enable: True
    - watch:
      - file: chrony_config
      - file: chrony_sources
# ----------------------------------------------------------------------------
# Name:         salt/states/windows/salt-minion.sls
# Description:  Salt state file for Packer provisioning to prepare and
#               configure salt-minion
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------

# Default onedir (3006+) configuration directory on Windows
{% set minion_path = 'C:\\ProgramData\\Salt Project\\Salt\\conf' %}

# Retrieve Salt Master (if supplied)
{% set salt_master = salt['environ.get']('SALT_MASTER', '') %}

# Configure salt-master (if supplied)
{% if salt_master %}
salt_master_conf:
  file.managed:
    - name: {{ minion_path }}\minion.d\master.conf
    - makedirs: True
    - contents: |
        master: {{ salt_master }}
    - order: 99990
{% endif %}

# Stop the minion service (started by the bootstrap) so it cannot regenerate
# an ID or keys for the build VM after they are removed below. This does not
# affect the salt-call process running this state.
salt_minion_stop:
  service.dead:
    - name: salt-minion
    - order: 99991

# Remove minion_id file
salt_minion_id_cleanup:
  file.absent:
    - name: {{ minion_path }}\minion_id
    - require:
      - service: salt_minion_stop
    - order: 99993

# Remove minion keys
salt_minion_keys_cleanup:
  file.absent:
    - name: {{ minion_path }}\pki\minion
    - require:
      - service: salt_minion_stop
    - order: 99994

# Start salt-minion automatically after boot, but delayed (the Windows
# equivalent of the Linux 60 second ExecStartPre sleep) so that guest
# customization / hostname changes complete before the minion ID is generated
salt_minion_delayed_start:
  cmd.run:
    - name: sc.exe config salt-minion start= delayed-auto
    - require:
      - service: salt_minion_stop
    - order: 99996
# ----------------------------------------------------------------------------
# Name:         salt/states/linux/systemd_ssh.sls
# Description:  Salt state file for Packer provisioning to disable systemd's
#               automatic SSH features (ssh-issue and ssh-generator)
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
{% set os = grains['os'] %}
{% set kernel_arg = 'systemd.ssh_auto=no' %}

systemd-ssh-issue:
  service.masked: []

{% if os == 'Ubuntu' %}
Add {{ kernel_arg }} to kernel command line:
  file.managed:
    - name: /etc/default/grub.d/99-systemd-ssh.cfg
    - makedirs: True
    - contents: |
        GRUB_CMDLINE_LINUX="$GRUB_CMDLINE_LINUX {{ kernel_arg }}"

Update grub for {{ kernel_arg }}:
  cmd.run:
    - name: update-grub
    - onchanges:
      - file: Add {{ kernel_arg }} to kernel command line

{% elif os in ['RedHat', 'CentOS Stream', 'Rocky'] %}
Add {{ kernel_arg }} to kernel command line:
  cmd.run:
    - name: grubby --update-kernel=ALL --args="{{ kernel_arg }}"
    - unless: grubby --info=ALL | grep -q "{{ kernel_arg }}"
{% endif %}
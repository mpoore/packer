# rhel_register.sls

{% set rhsm_org = salt['environ.get']('RHSM_ORG', 'default_value') %}
{% set rhsm_key = salt['environ.get']('RHSM_KEY', 'default_value') %}

{% if grains['os'] == 'RedHat' %}
# Register the system with Red Hat Subscription Manager and auto-attach a subscription
register_with_subscription_manager:
  cmd.run:
    - name: subscription-manager register --org={{ rhsm_org }} --activationkey={{ rhsm_key }}
    - unless: subscription-manager identity
    - retry:
        attempts: 3
        interval: 30
    - order: first

dump_rhsm_log:
  cmd.run:
    - name: tail -n 60 /var/log/rhsm/rhsm.log
    - onfail:
      - cmd: register_with_subscription_manager
{% endif %}
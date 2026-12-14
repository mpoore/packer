# rhel_register.sls

{% set rhsm_org = salt['environ.get']('RHSM_ORG', '') | trim %}
{% set rhsm_key = salt['environ.get']('RHSM_KEY', '') | trim %}

{% if grains['os'] == 'RedHat' %}
{% if rhsm_org and rhsm_key %}
# Register with RHSM via activation key (SCA: no subscription attach needed)
register_with_subscription_manager:
  cmd.run:
    - name: subscription-manager register --org={{ rhsm_org }} --activationkey={{ rhsm_key }}
    - unless: subscription-manager identity
    - retry:
        attempts: 3
        interval: 30
    - order: first

# 'unless' can mask a failed post-registration step, so prove content access works
verify_rhsm_content:
  cmd.run:
    - name: >-
        subscription-manager refresh &&
        dnf -q repolist --enabled | grep -q 'rhel-{{ grains['osmajorrelease'] }}-for-.*-baseos-rpms'
    - require:
      - cmd: register_with_subscription_manager
    - retry:
        attempts: 3
        interval: 30

dump_rhsm_log:
  cmd.run:
    - name: tail -n 60 /var/log/rhsm/rhsm.log
    - onfail_any:    # plain onfail only fires if ALL listed states fail
      - cmd: register_with_subscription_manager
      - cmd: verify_rhsm_content
{% else %}
rhsm_credentials_missing:
  test.fail_without_changes:
    - name: RHSM_ORG and/or RHSM_KEY not set in the environment
    - order: first
{% endif %}
{% endif %}
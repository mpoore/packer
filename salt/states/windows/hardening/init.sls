# ----------------------------------------------------------------------------
# Name:         salt/states/windows/hardening/init.sls
# Description:  Salt state file for Packer provisioning to harden Windows
#               Server against a subset of the CIS Level 1 Member Server
#               benchmark
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
# NOTE: CIS controls affecting WinRM (18.10.89.x: Basic auth, unencrypted
# traffic) and the built-in Administrator (rename, Admin Approval Mode) are
# deliberately NOT applied: Packer drives the build over WinRM as that account
# and would lose its connection mid-provisioning.

include:
  - hardening.accounts
  - hardening.audit
  - hardening.crypto
  - hardening.firewall
  - hardening.network
  - hardening.system
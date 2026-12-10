# ----------------------------------------------------------------------------
# Name:         salt/pillars/linux/ntp.sls
# Description:  Salt pillar file for linux NTP configuration
# Author:       Michael Poore (@mpoore / @mpoore.io)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------
timeservers:
  - tick.mpoore.cloud
  - tock.mpoore.cloud
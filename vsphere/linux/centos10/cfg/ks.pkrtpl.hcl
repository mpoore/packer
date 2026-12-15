# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
# WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
# COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
# OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

# CentOS Stream 10

### Installs from the first attached CD-ROM/DVD on the system.
cdrom

### Performs the kickstart installation in text mode.
### By default, kickstart installations are performed in graphical mode.
text

### Accepts the End User License Agreement.
eula --agreed

### Sets the language to use during installation and the default language to use on the installed system.
lang ${build_guestos_language}

### Sets the default keyboard type for the system.
keyboard ${build_guestos_keyboard}

### Configure network information for target system and activate network devices in the installer environment (optional)
### --onboot	  enable device at a boot time
### --device	  device to be activated and / or configured with the network command
### --bootproto	  method to obtain networking configuration for device (default dhcp)
### --noipv6	  disable IPv6 on this device
###
network --bootproto=dhcp

### Lock the root account.
rootpw --lock

### The selected profile will restrict root login.
### Add a user that can login and escalate privileges.
user --name=${build_username} --password=${build_password} --groups=wheel

### Configure firewall settings for the system.
### --enabled	reject incoming connections that are not in response to outbound requests
### --ssh		allow sshd service through the firewall
firewall --enabled --ssh

### Sets up the authentication options for the system.
### The SSDD profile sets sha512 to hash passwords. Passwords are shadowed by default
### See the manual page for authselect-profile for a complete list of possible options.
authselect select sssd

### Sets the state of SELinux on the installed system.
### Defaults to enforcing.
selinux --permissive

### Sets the system time zone.
timezone ${build_guestos_timezone}

### Sets how the boot loader should be installed.
bootloader --location=mbr --append="rhgb quiet crashkernel=auto"

### Initialize any invalid partition tables found on disks.
zerombr

### Removes partitions from the system, prior to creation of new partitions.
### By default, no partitions are removed.
### --linux	erases all Linux partitions.
### --initlabel Initializes a disk (or disks) by creating a default disk label for all disks in their respective architecture.
clearpart --all --initlabel

### Modify partition sizes for the virtual machine hardware.
### Create primary system partitions.
part /boot --fstype ext4 --size=1024 --label=BOOT
part /boot/efi --fstype vfat --size=1024 --label=EFI
part pv.01 --size=100 --grow

### Create a logical volume management (LVM) group.
volgroup vg0 pv.01

### Modify logical volume sizes for the virtual machine hardware.
### Create logical volumes.
logvol swap --fstype swap --name=swap --vgname=vg0 --size=8192 --label=SWAP
logvol /var --fstype xfs --name=var --vgname=vg0 --size=24576 --label=VAR
logvol / --fstype ext4 --name=root --vgname=vg0 --percent=100 --label=ROOT

### Modifies the default set of services that will run under the default runlevel.
services --enabled=NetworkManager,sshd

### Do not configure X on the installed system.
skipx

### Packages selection.
### Everything the build and the Salt Minion need is installed here, from the
### DVD, so %post does not depend on the distribution's online repos (not
### available on RHEL until it is registered, and mirrors can be unreliable).
%packages --ignoremissing --excludedocs
@core
-iwl*firmware
sudo
open-vm-tools
perl
# Salt Minion dependencies
dmidecode
openssl
pciutils
which
# Extra packages (build_guestos_packages)
%{ for package in split(" ", build_guestos_packages) ~}
%{ if package != "" ~}
${package}
%{ endif ~}
%{ endfor ~}
%end

### Post-installation commands.
### --erroronfail stops the installation if this script exits non-zero. Only
### the final Salt Minion check sets the exit status: anything else that fails
### is recorded in /root/ks-post.log but does not stop the build.
%post --erroronfail --log=/root/ks-post.log
### Enable EPEL
dnf install -y epel-release

### Install Salt Minion from the Salt Project repo only (its dependencies were
### installed from the DVD above). salt-repo-latest carries every release, so
### any salt_version can be pinned; retried in case of a transient failure.
curl -fsSL --retry 5 https://github.com/saltstack/salt-install-guide/releases/latest/download/salt.repo -o /etc/yum.repos.d/salt.repo
for attempt in 1 2 3; do
%{ if salt_version != "" ~}
  dnf install -y --disablerepo='*' --enablerepo=salt-repo-latest salt-${salt_version} salt-minion-${salt_version} && break
%{ else ~}
  dnf install -y --disablerepo='*' --enablerepo=salt-repo-latest salt-minion && break
%{ endif ~}
  sleep 30
done

### Configure sudoers
echo "${build_username} ALL=(ALL) NOPASSWD: ALL" >> /etc/sudoers.d/${build_username}
sed -i "s/^.*requiretty/#Defaults requiretty/" /etc/sudoers

### Fail the installation if the Salt Minion did not install
rpm -q salt salt-minion
%end

### Reboot after the installation is complete.
### --eject attempt to eject the media before rebooting.
reboot --eject
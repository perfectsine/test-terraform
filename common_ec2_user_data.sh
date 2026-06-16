#!/bin/bash

# Nexpose scan SSH user
useradd svc-nexpose
cat <<EOF >/etc/sudoers.d/svc-nexpose
# User rules for svc-nexpose
svc-nexpose ALL=(ALL) NOPASSWD:ALL
EOF

# mkdir /home/svc-nexpose/.ssh
# cat <<EOF >/home/svc-nexpose/.ssh/authorized_keys
# <scanner-public-ssh-key>
# EOF

# temporarily use password auth until CF can provide a scanner public key
echo 'svc-nexpose:${svc-nexpose-pw}' | chpasswd
sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/' /etc/ssh/sshd_config
sudo systemctl reload sshd

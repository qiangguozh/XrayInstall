#! /bin/bash

if [ $UID -ne 0 ]; then
    echo "Please run with root!"
    exit 1 
fi

iptables -A FORWARD -s 172.17.0.0/16 -j ACCEPT
iptables -A FORWARD -d 172.17.0.0/16 -j ACCEPT

echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
sysctl -p


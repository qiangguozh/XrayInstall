#! /bin/bash

if [ $UID -ne 0 ]; then
    echo "Please run with root!"
    exit 1 
fi

cat > /etc/docker/daemon.json <<EOF
{
  "dns": ["1.1.1.1", "1.0.0.1"]
}
EOF

systemctl restart docker

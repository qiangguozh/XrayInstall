#! /bin/bash

USER=$(whoami)

echo "Current user:$USER"

INSTALL_PATH=/home/$USER/argo_nginx_xray

echo "Install path:$INSTALL_PATH"


read -p "Please input your cloudflare tunnel token: " CF_TOKEN

echo "Your token is: $CF_TOKEN"

read -p "Plwase input yout uuid:" USER_UUID

echo "Your uuid is:$USER_UUID"

mkdir -p $INSTALL_PATH
touch $INSTALL_PATH/docker-compose.yml
mkdir -p $INSTALL_PATH/nginx/data
touch $INSTALL_PATH/nginx/nginx.conf
touch $INSTALL_PATH/nginx/default.conf
mkdir -p $INSTALL_PATH/xray
touch $INSTALL_PATH/xray/config.json

# configure the container
cat > $INSTALL_PATH/docker-compose.yml << EOF
services:
  tunnel:
    image: cloudflare/cloudflared:latest
    container_name: xray-tunnel
    command: tunnel --no-autoupdate run --token $CF_TOKEN
    network_mode: host
    restart: always

  nginx:
    image: nginx:alpine
    container_name: xray-nginx
    volumes:
      - $INSTALL_PATH/nginx/default.conf:/etc/nginx/conf.d/default.conf
      - $INSTALL_PATH/nginx/nginx.conf:/etc/nginx/nginx.conf
      - $INSTALL_PATH/nginx/data:/root/nginx
    network_mode: host
    restart: always

  xray:
    image: teddysun/xray
    container_name: xray-core
    volumes:
      - $INSTALL_PATH/xray/config.json:/etc/xray/config.json
    network_mode: host
    restart: always
EOF

# configure the nginx
cat > $INSTALL_PATH/nginx/nginx.conf << EOF
user  root;
worker_processes  auto;
error_log  /var/log/nginx/error.log notice;
pid        /run/nginx.pid;
events {
    worker_connections  1024;
}
http {
    include       /etc/nginx/mime.types;
    default_type  application/octet-stream;
    log_format  main  '\$remote_addr - \$remote_user [\$time_local] "\$request" '
                      '\$status \$body_bytes_sent "\$http_referer" '
                      '"\$http_user_agent" "\$http_x_forwarded_for"';
    access_log  /var/log/nginx/access.log  main;
    sendfile        on;
    #tcp_nopush     on;
    keepalive_timeout  65;
    gzip  on;
    include /etc/nginx/conf.d/*.conf;
    
    server {
            listen 8888;
            server_name 127.0.0.1;
    
            location / {
                    proxy_pass http://127.0.0.1:8001;
            }
    
            location /behappy/ {
                    proxy_pass http://127.0.0.1:8002/;
    
                    proxy_redirect off;
                    proxy_http_version 1.1;
                    proxy_set_header Upgrade \$http_upgrade;
                    proxy_set_header Connection "upgrade";
                    proxy_set_header Host \$host;
                    proxy_set_header X-Real-IP \$remote_addr;
                    proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
            }
    }

    server {
            listen 8001;
            server_name 127.0.0.1;
    
            location / {
                    try_files \$uri \$uri/ /index.html;
                    root /root/nginx/webs/www/dist;
                    index index.html;
            }
    }
    
}
EOF

mkdir -p $INSTALL_PATH/nginx/data/webs/www/dist

cat > $INSTALL_PATH/nginx/data/webs/www/dist/index.html <<EOF
<html>
<body>
    <div>Hello, nginx!<dev/>
</body>
</html>
EOF

# configure for the xray
cat > $INSTALL_PATH/xray/config.json << EOF
{
  "log": {
    "loglevel": "warning"
  },
  
  "dns": {
    "servers": [
      "https+local://1.1.1.1/dns-query",
      "localhost"
    ]
  },
  
  "routing": {
    "domainStrategy": "IPIfNonMatch",
    "rules": [
      {
        "ip": [
          "geoip:private"
        ],
        "outboundTag": "block"
      },
      {
        "ip": ["geoip:cn"],
        "outboundTag": "block"
      },
      {
        "domain": [
          "geosite:category-ads-all"
        ],
        "outboundTag": "block"
      }
    ]
  },
  
  "inbounds": [
    {
      "port": 8002,
      "listen": "127.0.0.1",
      "protocol": "vless",
      "settings": {
        "clients": [
          {
            "id": "$USER_UUID",
            "flow": ""
          }
        ],
        "decryption": "none"
      },
      "streamSettings": {
        "network": "ws",
        "security": "none",
        "wsSettings": {
          "path": "/",
          "Host": ""
        }
      }
    }
  ],
  
  "outbounds": [
    {
      "tag": "direct",
      "protocol": "freedom"
    },
    {
      "tag": "block",
      "protocol": "blackhole"
    }
  ]
}
EOF


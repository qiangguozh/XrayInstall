#! /bin/bash

echo "============== NGINX + VLESS + WS =============="

if [ "$(whoami)" != "root" ]; then
    echo "Please run with root!"
    exit 1
fi

# if [ ! -z "$SUDO_USER" ]; then
#     echo "Do not run with sudo.Please use the root user"
#     exit 1
# fi

apt install -y nginx curl

# Install Xray
bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install -u root

if systemctl is-active --quiet nginx; then
    echo "nginx is running,try to stop it..."
    systemctl stop nginx
    sleep 1
fi

read -p "Please input your domain: " NGINX_DOMAIN
read -p "Please input your uuid:" XRAY_UUID

PATH_CERTS=/root/nginx/certs/$NGINX_DOMAIN
PATH_WEB=/root/nginx/web/dist
mkdir -p $PATH_CERTS
mkdir -p $PATH_WEB


# Download web
curl -L -o $PATH_WEB/index.html \
	https://raw.githubusercontent.com/qiangguozh/XrayInstall/refs/heads/master/index.html

# Install acme
wget -O -  https://get.acme.sh | sh -s email=my@gmail.com
~/.acme.sh/acme.sh --set-default-ca --server letsencrypt
~/.acme.sh/acme.sh --issue --standalone -d $NGINX_DOMAIN
~/.acme.sh/acme.sh --install-cert -d $NGINX_DOMAIN \
        --cert-file $PATH_CERTS/cert.pem  \
        --key-file $PATH_CERTS/key.pem  \
        --fullchain-file $PATH_CERTS/fullchain.pem \
        --reloadcmd "systemctl restart nginx"

# Configure the nginx
cat > /etc/nginx/nginx.conf << EOF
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
    log_format  main  ' -  [] "" '
                      '  "" '
                      '"" ""';
    access_log  /var/log/nginx/access.log  main;
    sendfile        on;
    #tcp_nopush     on;
    keepalive_timeout  65;
    gzip  on;
    include /etc/nginx/conf.d/*.conf;

    server {
            listen 80;
            server_name $NGINX_DOMAIN;

            location / {
                rewrite ^(.*)$ https://\$host\$request_uri;
            }
    }

    server {
            listen 443 ssl;
            server_name $NGINX_DOMAIN;
            ssl_certificate $PATH_CERTS/fullchain.pem;
            ssl_certificate_key $PATH_CERTS/key.pem;

            location / {
                    proxy_pass http://127.0.0.1:8001;
            }

            location /behappy/ {
                proxy_pass http://localhost:30443/;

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
                    root $PATH_WEB;
                    index index.html;
            }
    }
}
EOF

# Configure the xray
cat > /usr/local/etc/xray/config.json << EOF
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
      "port": 30443,
      "protocol": "vless",
      "settings": {
        "clients": [
          {
            "id": "$XRAY_UUID",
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

systemctl restart xray
systemctl restart nginx



# mkdir -p /root/xray
# curl -L -o /root/xray/Xray-linux-64.zip https://github.com/XTLS/Xray-core/releases/latest/download/Xray-linux-64.zip
# unzip /root/xray/Xray-linux-64.zip -d /root/xray
# cp /root/xray/xray /usr/local/bin/
# chmod a+x /usr/local/bin/xray
# mkdir -p /usr/local/share/xray
# cp /root/xray/geoip.dat /usr/local/share/xray/geoip.dat
# cp /root/xray/geosite.dat /usr/local/share/xray/geosite.dat
# mkdir -p /var/log/xray
# touch /var/log/xray/access.log
# touch /var/log/xray/error.log
# mkdir -p /etc/xray
# rm -rf /root/xray

# USER=$(whoami)

## echo "Current user:$USER"
## 
## INSTALL_PATH=/home/$USER/argo_nginx_xray
## 
## echo "Install path:$INSTALL_PATH"
## 
## 
## 
## echo "Your token is: $CF_TOKEN"
## 
## read -p "Plwase input yout uuid:" USER_UUID
## 
## echo "Your uuid is:$USER_UUID"
## 
## mkdir -p $INSTALL_PATH
## touch $INSTALL_PATH/docker-compose.yml
## mkdir -p $INSTALL_PATH/nginx/data
## touch $INSTALL_PATH/nginx/nginx.conf
## touch $INSTALL_PATH/nginx/default.conf
## mkdir -p $INSTALL_PATH/xray
## touch $INSTALL_PATH/xray/config.json
## 
## # configure the container
## cat > $INSTALL_PATH/docker-compose.yml << EOF
## services:
##   tunnel:
##     image: cloudflare/cloudflared:latest
##     container_name: xray-tunnel
##     command: tunnel --no-autoupdate run --token $CF_TOKEN
##     network_mode: host
##     restart: always
## 
##   nginx:
##     image: nginx:alpine
##     container_name: xray-nginx
##     volumes:
##       - $INSTALL_PATH/nginx/default.conf:/etc/nginx/conf.d/default.conf
##       - $INSTALL_PATH/nginx/nginx.conf:/etc/nginx/nginx.conf
##       - $INSTALL_PATH/nginx/data:/root/nginx
##     network_mode: host
##     restart: always
## 
##   xray:
##     image: teddysun/xray
##     container_name: xray-core
##     volumes:
##       - $INSTALL_PATH/xray/config.json:/etc/xray/config.json
##     network_mode: host
##     restart: always
## EOF
## 
## # configure the nginx
## cat > $INSTALL_PATH/nginx/nginx.conf << EOF
## user  root;
## worker_processes  auto;
## error_log  /var/log/nginx/error.log notice;
## pid        /run/nginx.pid;
## events {
##     worker_connections  1024;
## }
## http {
##     include       /etc/nginx/mime.types;
##     default_type  application/octet-stream;
##     log_format  main  '\$remote_addr - \$remote_user [\$time_local] "\$request" '
##                       '\$status \$body_bytes_sent "\$http_referer" '
##                       '"\$http_user_agent" "\$http_x_forwarded_for"';
##     access_log  /var/log/nginx/access.log  main;
##     sendfile        on;
##     #tcp_nopush     on;
##     keepalive_timeout  65;
##     gzip  on;
##     include /etc/nginx/conf.d/*.conf;
##     
##     server {
##             listen 8888;
##             server_name 127.0.0.1;
##     
##             location / {
##                     proxy_pass http://127.0.0.1:8001;
##             }
##     
##             location /behappy/ {
##                     proxy_pass http://127.0.0.1:8002/;
##     
##                     proxy_redirect off;
##                     proxy_http_version 1.1;
##                     proxy_set_header Upgrade \$http_upgrade;
##                     proxy_set_header Connection "upgrade";
##                     proxy_set_header Host \$host;
##                     proxy_set_header X-Real-IP \$remote_addr;
##                     proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
##             }
##     }
## 
##     server {
##             listen 8001;
##             server_name 127.0.0.1;
##     
##             location / {
##                     try_files \$uri \$uri/ /index.html;
##                     root /root/nginx/webs/www/dist;
##                     index index.html;
##             }
##     }
##     
## }
## EOF
## 
## mkdir -p $INSTALL_PATH/nginx/data/webs/www/dist
## 
## cat > $INSTALL_PATH/nginx/data/webs/www/dist/index.html <<EOF
## <html>
## <body>
##     <div>Hello, nginx!<dev/>
## </body>
## </html>
## EOF
## 
## # configure for the xray
## cat > $INSTALL_PATH/xray/config.json << EOF
## {
##   "log": {
##     "loglevel": "warning"
##   },
##   
##   "dns": {
##     "servers": [
##       "https+local://1.1.1.1/dns-query",
##       "localhost"
##     ]
##   },
##   
##   "routing": {
##     "domainStrategy": "IPIfNonMatch",
##     "rules": [
##       {
##         "ip": [
##           "geoip:private"
##         ],
##         "outboundTag": "block"
##       },
##       {
##         "ip": ["geoip:cn"],
##         "outboundTag": "block"
##       },
##       {
##         "domain": [
##           "geosite:category-ads-all"
##         ],
##         "outboundTag": "block"
##       }
##     ]
##   },
##   
##   "inbounds": [
##     {
##       "port": 8002,
##       "listen": "127.0.0.1",
##       "protocol": "vless",
##       "settings": {
##         "clients": [
##           {
##             "id": "$USER_UUID",
##             "flow": ""
##           }
##         ],
##         "decryption": "none"
##       },
##       "streamSettings": {
##         "network": "ws",
##         "security": "none",
##         "wsSettings": {
##           "path": "/",
##           "Host": ""
##         }
##       }
##     }
##   ],
##   
##   "outbounds": [
##     {
##       "tag": "direct",
##       "protocol": "freedom"
##     },
##     {
##       "tag": "block",
##       "protocol": "blackhole"
##     }
##   ]
## }
## EOF


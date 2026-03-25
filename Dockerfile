FROM nginx:alpine-slim

RUN apk add --no-cache wget unzip curl

RUN curl -L -o /usr/local/bin/cloudflared \
		https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 \
	&& chmod a+x /usr/local/bin/cloudflared

RUN mkdir -p /root/xray \
        && curl -L -o /root/xray/Xray-linux-64.zip \
		https://github.com/XTLS/Xray-core/releases/latest/download/Xray-linux-64.zip \
        && unzip /root/xray/Xray-linux-64.zip -d /root/xray \
        && cp /root/xray/xray /usr/local/bin/ \
	&& chmod a+x /usr/local/bin/xray \
        && mkdir -p /usr/local/share/xray \
	&& cp /root/xray/geoip.dat /usr/local/share/xray/geoip.dat \
	&& cp /root/xray/geosite.dat /usr/local/share/xray/geosite.dat \
	&& mkdir -p /var/log/xray \
	&& touch /var/log/xray/access.log \
	&& touch /var/log/xray/error.log \
	&& mkdir -p /etc/xray \
	&& rm -rf /root/xray

RUN mkdir -p /root/nginx/webs/www/dist
RUN curl -L -o /root/nginx/webs/www/dist/index.html \
	https://raw.githubusercontent.com/qiangguozh/XrayInstall/refs/heads/master/index.html

ENV CF_TOKEN=your_cloudflared_token_here
ENV XRAY_UUID=12345678-1234-1234-5678-123456789012

RUN echo -e ' \
user  root;\n \
worker_processes  auto;\n \
error_log  /var/log/nginx/error.log notice;\n \
pid        /run/nginx.pid;\n \
events {\n \
    worker_connections  1024;\n \
}\n \
http {\n \
    include       /etc/nginx/mime.types;\n \
    default_type  application/octet-stream;\n \
    log_format  main  '\$remote_addr - \$remote_user [\$time_local] "\$request" '\n \
                      '\$status \$body_bytes_sent "\$http_referer" '\n \
                      '"\$http_user_agent" "\$http_x_forwarded_for"';\n \
    access_log  /var/log/nginx/access.log  main;\n \
    sendfile        on;\n \
    keepalive_timeout  65;\n \
    gzip  on;\n \
    include /etc/nginx/conf.d/*.conf;\n \
\n \
    server {\n \
        listen 8888;\n \
        server_name 127.0.0.1;\n \
\n \
        location / {\n \
            proxy_pass http://127.0.0.1:8001;\n \
        }\n \
\n \
        location /behappy/ {\n \
            proxy_pass http://127.0.0.1:8002/;\n \
\n \
            proxy_redirect off;\n \
            proxy_http_version 1.1;\n \
            proxy_set_header Upgrade $http_upgrade;\n \
            proxy_set_header Connection "upgrade";\n \
            proxy_set_header Host $host;\n \
            proxy_set_header X-Real-IP $remote_addr;\n \
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;\n \
        }\n \
    }\n \
\n \
    server {\n \
        listen 8001;\n \
        server_name 127.0.0.1;\n \
\n \
        location / {\n \
            root /root/nginx/webs/www/dist;\n \
            index index.html;\n \
            try_files $uri $uri/ /index.html;\n \
        }\n \
    }\n \
\n \
} \
' > /etc/nginx/nginx.conf

# generate the configuration for xray except the inbound
RUN echo -e ' \
{\n \
  "log": {\n \
    "loglevel": "warning",\n \
    "access": "/var/log/xray/access.log",\n \
    "error": "/var/log/xray/error.log"\n \
  },\n \
  "dns": {\n \
    "servers": [\n \
      "https+local://1.1.1.1/dns-query",\n \
      "localhost"\n \
    ]\n \
  },\n \
  "routing": {\n \
    "domainStrategy": "IPIfNonMatch",\n \
    "rules": [\n \
      {\n \
        "ip": [\n \
          "geoip:private"\n \
        ],\n \
        "outboundTag": "block"\n \
      },\n \
      {\n \
        "ip": ["geoip:cn"],\n \
        "outboundTag": "block"\n \
      },\n \
      {\n \
        "domain": [\n \
          "geosite:category-ads-all"\n \
        ],\n \
        "outboundTag": "block"\n \
      }\n \
    ]\n \
  },\n \
  "outbounds": [\n \
    {\n \
      "tag": "direct",\n \
      "protocol": "freedom"\n \
    },\n \
    {\n \
      "tag": "block",\n \
      "protocol": "blackhole"\n \
    }\n \
  ]\n \
} \ 
' > /etc/xray/main.json

# generate the boot script
RUN echo -e ' \
cat > /etc/xray/inbounds.json << EOF\n \
{\n \
    "inbounds": [\n \
        {\n \
            "port": 8002,\n \
            "protocol": "vless",\n \
            "settings": {\n \
                "clients": [\n \
                    {\n \
                        "id": "$XRAY_UUID",\n \
                        "flow": ""\n \
                    }\n \
                ],\n \
                "decryption": "none"\n \
            },\n \
            "streamSettings": {\n \
                "network": "ws",\n \
                "security": "none",\n \
                "wsSettings": {\n \
                    "path": "/",\n \
                    "Host": ""\n \
                }\n \
            }\n \
        }\n \
    ]\n \
}\n\
EOF\n\
\n\
cloudflared tunnel run --token $CF_TOKEN & \n \
nginx \n\
xray -confdir /etc/xray/ -format json \n \
' > /flylink

RUN chmod a+x /flylink 

CMD ["/flylink"]

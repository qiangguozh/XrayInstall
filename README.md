## 创建NGINX+VLESS+WS节点
需要切换到root用户执行以下命令：
```
sudo -s
bash -c "$(curl -L https://raw.githubusercontent.com/qiangguozh/XrayInstall/refs/heads/master/nginx_vless_ws.sh)"
```




## 单docker容器tunnel + nginx + xray方案
容器安装命令
```
docker run -d --restart=always \
    --network=bridge \
    -e CF_TOKEN=YOUR_TUNNEL_TOCKEN \
    -e XRAY_UUID=YOUR_UUID \
    --name=flylink \
    qiangguozh/flylink
```
此方案需要保证docker容器能上网,可能需要配置宿主机ip转发功能
```
bash -c "$(curl -L https://raw.githubusercontent.com/qiangguozh/XrayInstall/refs/heads/master/ipforward.sh)"
``` 
另外可以配置docker的dns
```
bash -c "$(curl -L https://raw.githubusercontent.com/qiangguozh/XrayInstall/refs/heads/master/dns4docker.sh)"
```

## 开启bbr加速
```
bash -c "$(curl -L https://raw.githubusercontent.com/qiangguozh/XrayInstall/refs/heads/master/bbr.sh)"
```

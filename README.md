# Xray VLESS+Reality 一键安装脚本

一个用于 **Ubuntu 全新系统** 的 Xray VLESS+Reality 代理一键安装脚本。

## 特性

- ✅ **全自动安装** —— 从安装 Docker 到启动服务，一键完成
- ✅ **自动生成密钥** —— UUID、Reality 公私钥对自动生成并填入
- ✅ **交互式配置** —— 只需输入端口号和伪装域名
- ✅ **自带 BBR 加速** —— 自动启用 Google BBR

## 快速开始

```bash
sudo bash xray-reality-setup.sh
```

## 系统要求

| 项目 | 要求 |
|------|------|
| 操作系统 | Ubuntu 20.04 / 22.04 / 24.04 LTS |
| 权限 | root 用户或 sudo 权限 |
| 网络 | 公网 IP（VPS） |

## 使用流程

1. SSH 登录到你的 VPS
2. 将 `xray-reality-setup.sh` 上传到 VPS
3. 运行：`sudo bash xray-reality-setup.sh`
4. 根据提示输入端口号和伪装域名
5. 脚本自动完成安装，输出客户端配置信息
6. 在 v2rayN/v2rayNG 中添加节点即可使用

## 安装过程中需要输入

```text
请输入代理端口:          ← 建议 10000-65535 之间选一个
请输入伪装网站域名:      ← 如 www.microsoft.com
额外伪装域名(可选):      ← 如 www.apple.com,www.bing.com
```

## 客户端配置参数

| 参数 | 说明 |
|------|------|
| 协议 | VLESS |
| 传输 | tcp |
| 安全 | reality |
| 流控 | xtls-rprx-vision |
| Fingerprint | chrome |

> 具体参数值在脚本运行完成后会全部打印出来，直接复制使用即可。

## 管理命令

```bash
# 查看容器状态
docker ps

# 查看最近日志
docker logs xray --tail 20

# 重启服务
docker restart xray

# 查看配置文件
cat /etc/xray/config.json

# 编辑配置
nano /etc/xray/config.json   # 改完后记得 docker restart xray
```

## 项目文件

```text
xray-reality-onekey/
├── xray-reality-setup.sh   ← 安装脚本
├── LICENSE                 ← MIT 协议
└── README.md               ← 本文件
```

## 技术栈

- **Xray-core** — 代理核心
- **VLESS** — 轻量传输协议
- **Reality** — 抗检测传输层
- **Docker** — 容器化部署
- **BBR** — TCP 加速

## 免责声明

本项目仅供学习和研究使用。使用者需遵守当地法律法规，使用者需自行承担一切法律责任。

## License

[MIT](LICENSE)

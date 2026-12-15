<div align="center">

# FlClashTier（简体中文）

</div>

本文档与 [README.md](README.md) 相同（主 README 即为中文版本）。

FlClashTier = FlClash + ZeroTier Core 双网络出口：单个 Android VPN 内同时运行
Mihomo（代理）与 ZeroTier（虚拟组网），并支持**私有 Planet（自建 ZeroTier 根服务器）**、
**多网络同时加入**与 **IPv6 over ZeroTier**。

最新特性：

- **四种路由模式（单选）**——纯 Clash / 纯 ZeroTier / 共存互不影响（默认）/
  Clash 走 ZeroTier（通过 ZT 内网连接部署在局域网里的 Clash 节点）
- **全新 ZeroTier 设置页**：运行状态卡片（节点 ID 一键复制、每个网络的状态/分配 IP/
  MAC/MTU/路由）、改动一键重启 VPN、四张带**动画链路示意图**的路由模式卡片、
  多 Network ID 行内校验与原子保存、私有 Planet 卡片、折叠使用步骤、诊断复制/导出
- **Dashboard 状态条**：首页顶部显示 ZeroTier 连接状态、已授权网络数与分配 IP，
  工具页入口副标题动态显示模式与运行状态
- **底层增强**：核心状态查询 API、空闲轮询降频（2ms→20ms）、IPv6 SNAT/DNAT（含校验和
  增量更新与 NDP）、Android 仅在 ZeroTier 启用时持有 WakeLock / WifiLock

详见 [README.md](README.md)。

- 架构设计文档：[ximalu/FlClashTier](https://github.com/ximalu/FlClashTier)
- 上游 FlClash：[chen08209/FlClash](https://github.com/chen08209/FlClash)

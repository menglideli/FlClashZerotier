class ZtStrings {
  ZtStrings._();

  static const String pageTitle = 'ZeroTier';

  static const String intro =
      'ZeroTier 网络互联：先在下方选择路由模式，再配置 Network ID。'
      '不同模式决定流量在 ZeroTier 与 Clash 之间的分工，'
      '改动后重启 VPN 生效。';

  static const String statusTitle = '运行状态';
  static const String refreshTooltip = '刷新状态';
  static const String statusLoading = '正在读取 ZeroTier 状态…';
  static const String statusUnavailable = '内核状态暂不可用（内核未启动或暂不支持状态查询）';
  static const String routeModeLabel = '路由模式';
  static const String engineLabel = '引擎';
  static const String vpnRunningShort = 'VPN 运行中';
  static const String vpnStoppedShort = 'VPN 未运行';
  static const String nodeIdLabel = '节点 ID';
  static const String nodeIdEmpty = '尚未生成';
  static const String copyTooltip = '复制';
  static const String copiedNodeId = '节点 ID 已复制到剪贴板';
  static const String portLabel = '绑定端口';
  static const String portEmpty = '未绑定';
  static const String customPlanetActive = '私有 Planet';
  static const String fallbackDirectNote = 'ZeroTier 未覆盖的流量将回退为直连。';
  static const String networksLabel = '网络';
  static const String noNetworksTitle = '没有活动的 ZeroTier 网络';
  static const String noActiveNetworks = '当前没有运行中的 ZeroTier 网络。';
  static const String configuredNetworksHint = '已保存 {count} 个网络，等待内核返回网络状态。';
  static const String assignedLabel = '分配地址';
  static const String assignedEmpty = '未分配地址';
  static const String macLabel = 'MAC';
  static const String mtuLabel = 'MTU';
  static const String routesEmpty = '无路由';
  static const String statusUnknown = '未知状态';
  static const String statusOk = '已授权';
  static const String statusRequesting = '请求配置中';
  static const String statusWaitingAuth = '等待授权';
  static const String statusDenied = '已拒绝';
  static const String statusNotFound = '网络不存在';
  static const String statusPortError = '端口错误';
  static const String statusClientTooOld = '客户端过旧';
  static const String statusAuthRequired = '等待认证';
  static const String engineStopped = '已停止';
  static const String engineStarting = '启动中';
  static const String engineRunning = '运行中';
  static const String engineStopping = '停止中';
  static const String engineUnknown = '未知';

  static const String restartBannerTitle = '配置已保存，当前 VPN 仍在使用旧配置';
  static const String restartBannerBody =
      '重启 VPN 后，新的路由模式、Network ID 与 Planet 设置才会生效。';
  static const String restartVpn = '重启 VPN';
  static const String startVpnToApply = '启动 VPN 以生效';
  static const String restarting = '正在重启 VPN…';
  static const String restartingShort = '重启中…';
  static const String restartRequested = '已请求重启 VPN，状态将自动刷新';
  static const String restartFailedPrefix = '重启 VPN 失败：';

  static const String routeModeSectionTitle = '路由模式';
  static const String routeModeSectionHint = '点选模式卡片，示意图展示流量实际走向。';
  static const String selectedPreviewTitle = '当前模式预览';
  static const String saving = '正在保存…';
  static const String savedRestartHint = '已保存，重启 VPN 后生效';
  static const String saveFailedPrefix = '保存失败：';
  static const String loadFailedPrefix = '读取配置失败：';

  static const String modeClashTitle = '纯 Clash';
  static const String modeClashDesc = '不启动 ZeroTier，行为与原版 FlClash 完全一致。';
  static const String modeZerotierTitle = '纯 ZeroTier';
  static const String modeZerotierDesc =
      '全部流量优先走 ZeroTier（需 ZT 网络下发默认路由/出口）；'
      'ZT 未覆盖的流量直连，不经 Clash 代理。';
  static const String modeCoexistTitle = '共存互不影响（默认）';
  static const String modeCoexistDesc =
      '命中 ZeroTier Managed Routes 的流量走 ZT 内网，'
      '其余流量交给 Clash 规则处理，两者互不干涉。';
  static const String modeClashOverZerotierTitle = 'Clash 走 ZeroTier';
  static const String modeClashOverZerotierDesc =
      '先由 Clash 规则决定去向，出站目标（代理服务器/直连目标）'
      '若命中 ZT 内网路由则改经 ZeroTier 承载——用于通过 ZT '
      '内网连接部署在局域网里的 Clash 节点。';
  static const String diagramNodePhone = '手机';
  static const String diagramNodeClash = 'Mihomo';
  static const String diagramNodeZeroTier = 'ZeroTier';
  static const String diagramNodeInternet = '互联网';
  static const String diagramNodeIntranet = '内网';
  static const String diagramLegendActive = '主路径';
  static const String diagramLegendSecondary = '回退/承载路径';
  static const String diagramLegendInactive = '未启用';

  static const String networkSectionTitle = 'ZeroTier Network ID';
  static const String networkSectionDesc =
      '可同时加入多个网络（每行一个 Network ID），全部留空 = 禁用。';
  static const String addNetwork = '添加网络';
  static const String removeRowTooltip = '删除此行';
  static const String nwidHint = '16 位十六进制 Network ID';
  static const String nwidLengthError = '需为 16 位十六进制（当前 {length} 位）';
  static const String nwidHexError = '仅允许 0-9、a-f 十六进制字符';
  static const String nwidDuplicateError = '该 Network ID 重复';
  static const String savedNetworks = '已保存 {count} 个网络，重启 VPN 后生效';
  static const String savedDisabled = '已清空网络（纯 mihomo 模式），重启 VPN 后生效';
  static const String nwidAutosaveHint = '修改后自动保存';
  static const String nwidClearedHint = '留空全部网络 = 禁用 ZeroTier';
  static const String nwidKeepSavedHint = '该项无效，已保留上一次有效值';

  static const String planetSectionTitle = '私有 Planet（自建 ZeroTier 根服务器）';
  static const String planetSectionDesc =
      '默认连接 ZeroTier 官方公共 planet。如果部署在自建 planet 上，'
      '请导入 planet 文件并开启开关，否则节点将永远无法到达你的控制器。';
  static const String useCustomPlanet = '使用私有 Planet';
  static const String planetNotImported = '未导入（使用 ZeroTier 官方公共服务）';
  static const String planetImported = '已导入（{size} 字节）';
  static const String planetEnabledSuffix = ' — 已启用，重启 VPN 生效';
  static const String planetDisabledSuffix = ' — 已关闭';
  static const String importFromFile = '文件导入';
  static const String importFromUrl = 'URL 导入';
  static const String deletePlanet = '删除 Planet';
  static const String planetBusyFile = '正在读取 planet 文件…';
  static const String planetBusyUrl = '正在下载 planet 文件…';
  static const String planetBusyUrlProgress = '正在下载 planet 文件… {percent}%';
  static const String planetBusySave = '正在写入 planet 文件…';
  static const String planetImportSuccess = '已导入 planet 文件（{size} 字节），重启 VPN 后生效。';
  static const String planetImportFailedPrefix = '导入失败：';
  static const String planetDeleteFailedPrefix = '删除失败：';
  static const String planetDownloadEmpty = '下载内容为空';
  static const String planetEmptyError = 'planet 文件为空';
  static const String planetTooLargeError = 'planet 文件过大（> {max} 字节）';
  static const String planetHeaderError =
      '文件格式错误：首字节应为 0x01（planet），当前为 0x{value}';
  static const String planetNeedFile = '请先导入私有 planet 文件（文件导入 / URL 导入），再开启此开关。';
  static const String planetDeleteConfirm = '删除已导入的私有 planet 文件？删除后将自动切回官方 planet。';
  static const String planetDeleteSuccess = '已删除私有 planet 文件。';
  static const String planetDialogTitle = '私有 Planet';
  static const String planetUrlDialogTitle = '从 URL 导入 Planet';
  static const String planetUrlHint = 'https://example.com/planet';
  static const String planetUrlRequiredError = '请输入 planet 文件 URL';
  static const String planetUrlInvalidError = '请输入不含账号密码的 HTTPS 文件直链';

  static const String usageStepsTitle = '使用步骤';
  static const List<String> usageSteps = [
    '1. 先在「配置文件」页导入 Clash 配置（订阅链接/文件），此时首页才会出现启动 VPN 的按钮。',
    '2. 在本页填写 ZeroTier Network ID（可在 ZeroTier Central 或你的自建控制器创建网络后获得）；'
        '需要进入多个内网时，点「添加网络」逐行填入每个网络的 ID。',
    '3. 自建网络：导入你的私有 planet 文件并开启「使用私有 Planet」。',
    '4. 启动 VPN（首次会弹出系统授权），然后在控制器上授权本机节点。',
    '5. 修改 Network ID / Planet / 路由模式后需重启 VPN 才生效；'
        '路由模式选「纯 Clash」或清空全部 Network ID 后为纯 mihomo 模式。',
  ];

  static const String diagnosticsTitle = '诊断与导出';
  static const String diagnosticsDesc = '导出当前 ZeroTier 状态与脱敏后的 zerotier.json，便于反馈问题。';
  static const String copyDiagnostics = '复制诊断信息';
  static const String exportDiagnostics = '导出到 HomeDir';
  static const String diagnosticsExporting = '正在生成诊断信息…';
  static const String diagnosticsCopied = '诊断信息已复制到剪贴板';
  static const String diagnosticsExported = '诊断文件已导出：{path}';
  static const String diagnosticsFailedPrefix = '导出失败：';

  static String fill(String template, Map<String, Object> values) {
    var result = template;
    values.forEach((key, value) {
      result = result.replaceAll('{$key}', '$value');
    });
    return result;
  }

  static String nwidLengthErrorText(int length) {
    return fill(nwidLengthError, {'length': length});
  }

  static String savedNetworksText(int count) {
    return fill(savedNetworks, {'count': count});
  }

  static String configuredNetworksHintText(int count) {
    return fill(configuredNetworksHint, {'count': count});
  }

  static String routesCountText(int count) {
    return '路由 $count 条';
  }

  static String planetImportedText(int bytes) {
    return fill(planetImported, {'size': bytes});
  }

  static String planetTooLargeErrorText(int maxBytes) {
    return fill(planetTooLargeError, {'max': maxBytes});
  }

  static String planetHeaderErrorText(String hex) {
    return fill(planetHeaderError, {'value': hex});
  }

  static String planetImportSuccessText(int bytes) {
    return fill(planetImportSuccess, {'size': bytes});
  }

  static String planetUrlProgressText(int percent) {
    return fill(planetBusyUrlProgress, {'percent': percent});
  }

  static String saveFailed(Object error) => '$saveFailedPrefix$error';

  static String loadFailed(Object error) => '$loadFailedPrefix$error';

  static String restartFailed(Object error) => '$restartFailedPrefix$error';

  static String planetImportFailed(Object error) =>
      '$planetImportFailedPrefix$error';

  static String planetDeleteFailed(Object error) =>
      '$planetDeleteFailedPrefix$error';

  static String diagnosticsExportedText(String path) {
    return fill(diagnosticsExported, {'path': path});
  }

  static String diagnosticsFailed(Object error) =>
      '$diagnosticsFailedPrefix$error';
}

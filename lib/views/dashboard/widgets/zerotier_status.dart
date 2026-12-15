import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/zerotier_status.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/zerotier.dart';
import 'package:fl_clash/views/zerotier.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

class ZeroTierLocalConfig {
  final List<String> networkIds;
  final String routeMode;

  const ZeroTierLocalConfig({
    required this.networkIds,
    required this.routeMode,
  });

  static const empty = ZeroTierLocalConfig(
    networkIds: [],
    routeMode: 'coexist',
  );

  bool get isConfigured => networkIds.isNotEmpty;

  String get modeLabel => zeroTierRouteModeLabel(routeMode);
}

String normalizeZeroTierRouteMode(Object? value) {
  if (value is! String) {
    return 'coexist';
  }
  switch (value) {
    case 'clash':
    case 'zerotier':
    case 'coexist':
    case 'clash-over-zerotier':
      return value;
    default:
      return 'coexist';
  }
}

String zeroTierRouteModeLabel(String mode) {
  if (mode == 'clash') {
    return '纯 Clash';
  }
  if (mode == 'zerotier') {
    return '纯 ZeroTier';
  }
  if (mode == 'clash-over-zerotier') {
    return 'Clash 走 ZT';
  }
  return '共存';
}

Future<ZeroTierLocalConfig> readZeroTierLocalConfig() async {
  try {
    final homeDir = await appPath.homeDirPath;
    final file = File(p.join(homeDir, 'zerotier.json'));
    if (!await file.exists()) {
      return ZeroTierLocalConfig.empty;
    }
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map<String, dynamic>) {
      return ZeroTierLocalConfig.empty;
    }
    final ids = <String>[];
    final rawList = decoded['network-ids'];
    if (rawList is List) {
      for (final item in rawList) {
        final value = (item is String ? item : '').trim().toLowerCase();
        if (value.isNotEmpty) {
          ids.add(value);
        }
      }
    } else {
      final rawLegacy = decoded['network-id'];
      final legacy = rawLegacy is String
          ? rawLegacy.trim().toLowerCase()
          : '';
      if (legacy.isNotEmpty) {
        ids.add(legacy);
      }
    }
    return ZeroTierLocalConfig(
      networkIds: ids,
      routeMode: normalizeZeroTierRouteMode(decoded['route-mode']),
    );
  } catch (_) {
    return ZeroTierLocalConfig.empty;
  }
}

String zeroTierConnectionLabel(
  ZeroTierStatus? status, {
  required bool coreAvailable,
}) {
  if (!coreAvailable) {
    return '核心未连接';
  }
  if (status == null) {
    return '等待状态';
  }
  if (!status.enabled) {
    return '未启用';
  }
  if (status.running) {
    return '运行中';
  }
  switch (status.engineState) {
    case 'STARTING':
      return '启动中';
    case 'STOPPING':
      return '停止中';
    case 'STOPPED':
      return '已停止';
    case 'RUNNING':
      return '已停止';
    default:
      return status.engineState.isEmpty ? '已停止' : status.engineState;
  }
}

class ZeroTierStatusSnapshot {
  final ZeroTierLocalConfig config;
  final bool coreAvailable;
  final ZeroTierStatus? status;

  const ZeroTierStatusSnapshot({
    required this.config,
    required this.coreAvailable,
    this.status,
  });

  bool get isConfigured => config.isConfigured;

  int get networkCount {
    final networks = status?.networks;
    if (networks != null && networks.isNotEmpty) {
      return networks.length;
    }
    return config.networkIds.length;
  }

  String get connectionLabel {
    return zeroTierConnectionLabel(status, coreAvailable: coreAvailable);
  }

  int get _authorizedCount {
    final networks = status?.networks;
    if (networks == null || networks.isEmpty) {
      return 0;
    }
    return networks.where((network) => network.statusName == 'OK').length;
  }

  String get authorizedLabel {
    final networks = status?.networks;
    if (networks == null || networks.isEmpty) {
      return '';
    }
    return '已授权 $_authorizedCount/${networks.length}';
  }

  List<String> get assignedIps {
    final networks = status?.networks;
    if (networks == null || networks.isEmpty) {
      return const [];
    }
    final result = <String>[];
    for (final network in networks) {
      for (final cidr in network.assigned) {
        final ip = cidr.split('/').first.trim();
        if (ip.isNotEmpty && !result.contains(ip)) {
          result.add(ip);
        }
      }
    }
    return result;
  }

  String get assignedSummary {
    final networks = status?.networks;
    if (networks == null || networks.isEmpty) {
      return '';
    }
    final ips = assignedIps;
    if (ips.isNotEmpty) {
      return ips.join(', ');
    }
    if (_authorizedCount > 0) {
      return '未分配 IP';
    }
    return '等待授权';
  }

  String get stripSummary {
    final parts = <String>[
      connectionLabel,
      if (authorizedLabel.isNotEmpty) authorizedLabel,
      if (assignedSummary.isNotEmpty) assignedSummary,
    ];
    return parts.join(' · ');
  }

  String get toolsSubtitle {
    final statusText = isConfigured ? connectionLabel : '未配置';
    return '${config.modeLabel} · $networkCount 个网络 · $statusText';
  }
}

bool isZeroTierCoreAvailable(WidgetRef ref) {
  return ref.read(coreStatusProvider) == CoreStatus.connected;
}

Future<ZeroTierStatusSnapshot> fetchZeroTierStatusSnapshot({
  required bool coreAvailable,
}) async {
  final config = await readZeroTierLocalConfig();
  ZeroTierStatus? status;
  if (config.isConfigured && coreAvailable) {
    status = await fetchZeroTierStatus();
  }
  return ZeroTierStatusSnapshot(
    config: config,
    coreAvailable: coreAvailable,
    status: status,
  );
}

class ZeroTierStatusStrip extends ConsumerStatefulWidget {
  const ZeroTierStatusStrip({super.key});

  @override
  ConsumerState<ZeroTierStatusStrip> createState() =>
      _ZeroTierStatusStripState();
}

class _ZeroTierStatusStripState extends ConsumerState<ZeroTierStatusStrip> {
  static const _pollInterval = Duration(seconds: 3);

  Timer? _timer;
  ZeroTierStatusSnapshot? _snapshot;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(_pollInterval, (_) {
      _refresh();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_refreshing) {
      return;
    }
    _refreshing = true;
    try {
      final coreAvailable = isZeroTierCoreAvailable(ref);
      final snapshot = await fetchZeroTierStatusSnapshot(
        coreAvailable: coreAvailable,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _snapshot = snapshot;
      });
    } catch (_) {
      return;
    } finally {
      _refreshing = false;
    }
  }

  Color _dotColor(BuildContext context, ZeroTierStatusSnapshot snapshot) {
    final colorScheme = Theme.of(context).colorScheme;
    if (!snapshot.coreAvailable || snapshot.status == null) {
      return colorScheme.outline;
    }
    final status = snapshot.status!;
    if (!status.enabled) {
      return colorScheme.outline;
    }
    if (status.running) {
      return Colors.green;
    }
    if (status.engineState == 'STARTING' ||
        status.engineState == 'STOPPING') {
      return Colors.orange;
    }
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    if (snapshot == null || !snapshot.isConfigured) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: 14.mAp),
      child: SizedBox(
        width: double.infinity,
        child: CommonCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          onPressed: () {
            BaseNavigator.push(context, const ZeroTierView());
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Tooltip(
                    message: snapshot.connectionLabel,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: _dotColor(context, snapshot),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'ZeroTier',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      snapshot.config.modeLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${snapshot.networkCount} 个网络',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                snapshot.stripSummary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:convert';

import 'package:fl_clash/models/zerotier_status.dart';
import 'package:fl_clash/views/zerotier/zt_config_utils.dart';

Map<String, dynamic> ztStatusToJson(ZeroTierStatus status) {
  return {
    'enabled': status.enabled,
    'routeMode': status.routeMode,
    'engineState': status.engineState,
    'running': status.running,
    'port': status.port,
    'customPlanet': status.customPlanet,
    'fallbackDirect': status.fallbackDirect,
    'networks': status.networks
        .map(
          (network) => {
            'status': network.status,
            'statusName': network.statusName,
            'mtu': network.mtu,
            'assignedCount': network.assigned.length,
            'routeCount': network.routes.length,
          },
        )
        .toList(),
  };
}

String buildZtDiagnosticsJson({
  required Map<String, dynamic> config,
  required ZeroTierStatus? status,
  required int planetFileSize,
  required bool planetEnabled,
  required DateTime generatedAt,
}) {
  final payload = <String, dynamic>{
    'generatedAt': generatedAt.toIso8601String(),
    'zerotierConfigSanitized': ztSanitizeConfig(config),
    'planetFileSize': planetFileSize,
    'planetEnabled': planetEnabled,
    'statusAvailable': status != null,
    'status': status == null ? null : ztStatusToJson(status),
  };
  return const JsonEncoder.withIndent('  ').convert(payload);
}

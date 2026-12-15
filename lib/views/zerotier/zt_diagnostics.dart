import 'dart:convert';

import 'package:fl_clash/models/zerotier_status.dart';
import 'package:fl_clash/views/zerotier/zt_config_utils.dart';

Map<String, dynamic> ztStatusToJson(ZeroTierStatus status) {
  return {
    'enabled': status.enabled,
    'routeMode': status.routeMode,
    'engineState': status.engineState,
    'running': status.running,
    'nodeId': status.nodeId,
    'port': status.port,
    'customPlanet': status.customPlanet,
    'fallbackDirect': status.fallbackDirect,
    'networks': status.networks
        .map(
          (network) => {
            'nwid': network.nwid,
            'status': network.status,
            'statusName': network.statusName,
            'mac': network.mac,
            'mtu': network.mtu,
            'assigned': network.assigned,
            'routes': network.routes
                .map(
                  (route) => {
                    'target': route.target,
                    'via': route.via,
                    'metric': route.metric,
                  },
                )
                .toList(),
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

class ZeroTierRoute {
  final String target;
  final String? via;
  final int metric;

  const ZeroTierRoute({
    required this.target,
    this.via,
    required this.metric,
  });

  factory ZeroTierRoute.fromJson(Map<String, dynamic> json) {
    final via = json['via'];
    return ZeroTierRoute(
      target: json['target'] as String? ?? '',
      via: via is String && via.isNotEmpty ? via : null,
      metric: (json['metric'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {'target': target, 'via': via, 'metric': metric};
  }
}

class ZeroTierNetworkStatus {
  final String nwid;
  final int status;
  final String statusName;
  final String mac;
  final int mtu;
  final List<String> assigned;
  final List<ZeroTierRoute> routes;

  const ZeroTierNetworkStatus({
    required this.nwid,
    required this.status,
    required this.statusName,
    required this.mac,
    required this.mtu,
    required this.assigned,
    required this.routes,
  });

  factory ZeroTierNetworkStatus.fromJson(Map<String, dynamic> json) {
    final rawAssigned = json['assigned'];
    final assigned = <String>[];
    if (rawAssigned is List) {
      for (final item in rawAssigned) {
        if (item is String) {
          assigned.add(item);
        }
      }
    }
    final rawRoutes = json['routes'];
    final routes = <ZeroTierRoute>[];
    if (rawRoutes is List) {
      for (final item in rawRoutes) {
        if (item is Map) {
          routes.add(
            ZeroTierRoute.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    return ZeroTierNetworkStatus(
      nwid: json['nwid'] as String? ?? '',
      status: (json['status'] as num?)?.toInt() ?? 0,
      statusName: json['statusName'] as String? ?? 'UNKNOWN',
      mac: json['mac'] as String? ?? '',
      mtu: (json['mtu'] as num?)?.toInt() ?? 0,
      assigned: assigned,
      routes: routes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'nwid': nwid,
      'status': status,
      'statusName': statusName,
      'mac': mac,
      'mtu': mtu,
      'assigned': assigned,
      'routes': routes.map((route) => route.toJson()).toList(),
    };
  }
}

class ZeroTierStatus {
  final bool enabled;
  final String routeMode;
  final String engineState;
  final bool running;
  final String nodeId;
  final int port;
  final bool customPlanet;
  final bool fallbackDirect;
  final List<ZeroTierNetworkStatus> networks;

  const ZeroTierStatus({
    required this.enabled,
    required this.routeMode,
    required this.engineState,
    required this.running,
    required this.nodeId,
    required this.port,
    required this.customPlanet,
    required this.fallbackDirect,
    required this.networks,
  });

  const ZeroTierStatus.empty()
    : enabled = false,
      routeMode = 'coexist',
      engineState = 'STOPPED',
      running = false,
      nodeId = '',
      port = 0,
      customPlanet = false,
      fallbackDirect = false,
      networks = const [];

  factory ZeroTierStatus.fromJson(Map<String, dynamic> json) {
    final rawNetworks = json['networks'];
    final networks = <ZeroTierNetworkStatus>[];
    if (rawNetworks is List) {
      for (final item in rawNetworks) {
        if (item is Map) {
          networks.add(
            ZeroTierNetworkStatus.fromJson(
              Map<String, dynamic>.from(item),
            ),
          );
        }
      }
    }
    return ZeroTierStatus(
      enabled: json['enabled'] as bool? ?? false,
      routeMode: json['routeMode'] as String? ?? 'coexist',
      engineState: json['engineState'] as String? ?? 'STOPPED',
      running: json['running'] as bool? ?? false,
      nodeId: json['nodeId'] as String? ?? '',
      port: (json['port'] as num?)?.toInt() ?? 0,
      customPlanet: json['customPlanet'] as bool? ?? false,
      fallbackDirect: json['fallbackDirect'] as bool? ?? false,
      networks: networks,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'enabled': enabled,
      'routeMode': routeMode,
      'engineState': engineState,
      'running': running,
      'nodeId': nodeId,
      'port': port,
      'customPlanet': customPlanet,
      'fallbackDirect': fallbackDirect,
      'networks': networks.map((network) => network.toJson()).toList(),
    };
  }
}

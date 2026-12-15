import 'dart:convert';

import 'package:fl_clash/core/desktop/model.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/core/method.dart';
import 'package:fl_clash/models/zerotier_status.dart';
import 'package:flutter_test/flutter_test.dart';

class _StatusCoreHandler extends CoreHandlerInterface {
  _StatusCoreHandler(this.result);

  final Object? result;
  final List<CoreMethod> methods = [];

  @override
  Future<CoreLifecycleResult> start() async => const CoreLifecycleResult(
    revision: 1,
    outcome: CoreLifecycleOutcome.applied,
  );

  @override
  Future<CoreLifecycleResult> restart() => start();

  @override
  Future<CoreLifecycleResult> stop() => start();

  @override
  Future<CoreLifecycleResult> close() => start();

  @override
  Future<T?> invokeMethod<T>({
    required CoreMethod method,
    Object? arguments,
    Duration? timeout,
  }) async {
    methods.add(method);
    return result as T?;
  }
}

void main() {
  test('CoreMethod exposes getZeroTierStatus', () {
    final call = const CoreMethodCall(
      id: 'zt#1',
      method: CoreMethod.getZeroTierStatus,
    );
    expect(call.toJson(), containsPair('method', 'getZeroTierStatus'));
    expect(
      CoreMethodCall.fromJson(call.toJson()).method,
      CoreMethod.getZeroTierStatus,
    );
  });

  test('ZeroTierStatus.empty has disabled defaults', () {
    const status = ZeroTierStatus.empty();
    expect(status.enabled, isFalse);
    expect(status.routeMode, 'coexist');
    expect(status.engineState, 'STOPPED');
    expect(status.running, isFalse);
    expect(status.nodeId, isEmpty);
    expect(status.port, 0);
    expect(status.customPlanet, isFalse);
    expect(status.fallbackDirect, isFalse);
    expect(status.networks, isEmpty);
  });

  test('ZeroTierStatus.fromJson parses camelCase status contract', () {
    final raw = jsonDecode(
      jsonEncode({
        'enabled': true,
        'routeMode': 'zerotier',
        'engineState': 'RUNNING',
        'running': true,
        'nodeId': '123456789a',
        'port': 9994,
        'customPlanet': true,
        'fallbackDirect': true,
        'networks': [
          {
            'nwid': 'b6079f73c6c0eb31',
            'status': 1,
            'statusName': 'OK',
            'mac': '0a1478050001',
            'mtu': 2800,
            'assigned': ['10.147.20.5/24'],
            'routes': [
              {
                'target': '192.168.196.0/24',
                'via': '10.147.20.1',
                'metric': 10,
              },
              {'target': '10.0.0.0/8', 'via': null, 'metric': 1},
            ],
          },
        ],
      }),
    ) as Map<String, dynamic>;

    final status = ZeroTierStatus.fromJson(raw);
    expect(status.enabled, isTrue);
    expect(status.routeMode, 'zerotier');
    expect(status.engineState, 'RUNNING');
    expect(status.running, isTrue);
    expect(status.nodeId, '123456789a');
    expect(status.port, 9994);
    expect(status.customPlanet, isTrue);
    expect(status.fallbackDirect, isTrue);
    expect(status.networks, hasLength(1));

    final network = status.networks.single;
    expect(network.nwid, 'b6079f73c6c0eb31');
    expect(network.status, 1);
    expect(network.statusName, 'OK');
    expect(network.mac, '0a1478050001');
    expect(network.mtu, 2800);
    expect(network.assigned, ['10.147.20.5/24']);
    expect(network.routes, hasLength(2));
    expect(network.routes.first.target, '192.168.196.0/24');
    expect(network.routes.first.via, '10.147.20.1');
    expect(network.routes.first.metric, 10);
    expect(network.routes.last.via, isNull);
  });

  test('CoreHandlerInterface getZeroTierStatus parses core result', () async {
    final handler = _StatusCoreHandler({
      'enabled': true,
      'routeMode': 'coexist',
      'engineState': 'RUNNING',
      'running': true,
      'nodeId': 'abcdef0123',
      'port': 9994,
      'customPlanet': false,
      'fallbackDirect': false,
      'networks': [],
    });

    final status = await handler.getZeroTierStatus();
    expect(handler.methods, [CoreMethod.getZeroTierStatus]);
    expect(status, isNotNull);
    expect(status!.nodeId, 'abcdef0123');
    expect(status.networks, isEmpty);
  });

  test('CoreHandlerInterface getZeroTierStatus treats null as unavailable', () async {
    final handler = _StatusCoreHandler(null);
    expect(await handler.getZeroTierStatus(), isNull);
  });
}

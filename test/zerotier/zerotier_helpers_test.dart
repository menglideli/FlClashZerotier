import 'package:fl_clash/models/zerotier_status.dart';
import 'package:fl_clash/views/zerotier/zt_diagnostics.dart';
import 'package:fl_clash/views/zerotier/zt_config_utils.dart';
import 'package:fl_clash/views/zerotier/zt_route_mode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('diagnostics exclude private state and preserve counts', () {
    final data = buildZtDiagnosticsJson(
      config: {'network-id': '123456789abcdef0', 'secret': 'private-value'},
      status: ZeroTierStatus.fromJson({
        'nodeId': '12345fedcb',
        'networks': [
          {
            'nwid': '123456789abcdef0',
            'mac': 'aa:bb:cc:dd:ee:ff',
            'assigned': ['192.0.2.1/24'],
            'routes': [
              {'target': '198.51.100.0/24', 'via': '192.0.2.2'},
            ],
          },
        ],
      }),
      planetFileSize: 0,
      planetEnabled: false,
      generatedAt: DateTime.utc(2026),
    );
    for (final value in [
      '12345fedcb',
      '123456789abcdef0',
      'aa:bb:cc',
      '192.0.2.',
      '198.51.100.',
      'private-value',
    ]) {
      expect(data, isNot(contains(value)));
    }
    expect(data, contains('"assignedCount": 1'));
    expect(data, contains('"routeCount": 1'));
  });

  group('ztValidateNwid', () {
    test('accepts empty and 16-hex values', () {
      expect(ztValidateNwid(''), isNull);
      expect(ztValidateNwid('  '), isNull);
      expect(ztValidateNwid('0123456789abcdef'), isNull);
      expect(ztValidateNwid('0123456789ABCDEF'), isNull);
    });

    test('reports length and character errors', () {
      expect(ztValidateNwid('1234'), contains('16'));
      expect(ztValidateNwid('0123456789abcde'), contains('15'));
      expect(ztValidateNwid('0123456789abcdeZ'), isNotNull);
    });
  });

  group('ztNetworkIdsFromConfig', () {
    test(
      'merges network-ids then legacy network-id, lowercases and dedupes',
      () {
        final ids = ztNetworkIdsFromConfig({
          'network-id': 'ABCDEF0123456789',
          'network-ids': [
            '0123456789ABCDEF',
            '0123456789abcdef',
            ' ',
            'fedcba9876543210',
          ],
        });
        expect(ids, [
          '0123456789abcdef',
          'fedcba9876543210',
          'abcdef0123456789',
        ]);
      },
    );

    test('dedupes legacy network-id already present in network-ids', () {
      expect(
        ztNetworkIdsFromConfig({
          'network-ids': ['ABCDEF0123456789'],
          'network-id': 'abcdef0123456789',
        }),
        ['abcdef0123456789'],
      );
    });

    test('falls back to legacy network-id', () {
      expect(ztNetworkIdsFromConfig({'network-id': 'ABCDEF0123456789'}), [
        'abcdef0123456789',
      ]);
      expect(ztNetworkIdsFromConfig({}), isEmpty);
    });
  });

  group('route mode normalization', () {
    test('keeps known modes and defaults to coexist', () {
      expect(ztNormalizeRouteMode('clash'), 'clash');
      expect(ztNormalizeRouteMode('zerotier'), 'zerotier');
      expect(
        ztNormalizeRouteMode('clash-over-zerotier'),
        'clash-over-zerotier',
      );
      expect(ztNormalizeRouteMode('coexist'), 'coexist');
      expect(ztNormalizeRouteMode('unknown'), 'coexist');
      expect(ztNormalizeRouteMode(null), 'coexist');
      expect(ZtRouteMode.fromValue('clash').value, 'clash');
      expect(ZtRouteMode.fromValue('bad').value, 'coexist');
    });
  });

  group('planet validation', () {
    test('validates bytes', () {
      expect(ztValidatePlanetBytes([]), isNotNull);
      expect(
        ztValidatePlanetBytes(List<int>.filled(ztPlanetMaxBytes + 1, 0)),
        isNotNull,
      );
      expect(ztValidatePlanetBytes([0x02, 0x00]), contains('0x02'));
      expect(ztValidatePlanetBytes([0x01, 0x00, 0x00]), isNull);
    });

    test('validates URLs', () {
      expect(ztValidatePlanetUrl(''), isNotNull);
      expect(ztValidatePlanetUrl('ftp://example.com/planet'), isNotNull);
      expect(ztValidatePlanetUrl('not a url'), isNotNull);
      expect(ztValidatePlanetUrl('https://example.com/planet'), isNull);
      expect(ztValidatePlanetUrl('http://10.0.0.1/planet'), isNotNull);
      expect(ztValidatePlanetUrl('https://u:p@example.org'), isNotNull);
    });
  });

  group('sanitization', () {
    test('limits downloads even without content length', () async {
      final chunks = Stream<List<int>>.fromIterable([
        [1],
        List.filled(ztPlanetMaxBytes, 2),
      ]);
      await expectLater(ztReadPlanetStream(chunks), throwsA(isA<String>()));
      expect(await ztReadPlanetStream(Stream.value([1, 2])), [1, 2]);
    });

    test('exports only the known non-identifying config fields', () {
      expect(
        ztSanitizeConfig({
          'network-ids': ['0123456789abcdef'],
          'network-id': 'fedcba9876543210',
          'route-mode': 'coexist',
          'use-custom-planet': true,
          'api-token': 'secret-token',
          'nested': {'password': 'sensitive'},
        }),
        {'networkCount': 2, 'route-mode': 'coexist', 'use-custom-planet': true},
      );
    });

    test('masks short network ids fully', () {
      expect(ztMaskNetworkId('abcd'), '****');
      expect(ztMaskNetworkId(''), '');
      expect(ztMaskNetworkId('0123456789abcdef'), '0123…cdef');
    });
  });

  group('route diagrams', () {
    test('provides links for every mode', () {
      for (final mode in ZtRouteMode.values) {
        final links = buildZtDiagramLinks(mode);
        expect(links, isNotEmpty);
        final activeNodes = activeZtDiagramNodes(mode);
        expect(activeNodes, contains(ZtDiagramNode.phone));
      }
      final clashLinks = buildZtDiagramLinks(ZtRouteMode.clash);
      expect(
        clashLinks.any(
          (link) =>
              link.to == ZtDiagramNode.zerotier &&
              link.kind == ZtDiagramLinkKind.inactive,
        ),
        isTrue,
      );
      final clashOverLinks = buildZtDiagramLinks(ZtRouteMode.clashOverZerotier);
      expect(
        clashOverLinks.any(
          (link) =>
              link.from == ZtDiagramNode.clash &&
              link.to == ZtDiagramNode.zerotier &&
              link.kind != ZtDiagramLinkKind.inactive,
        ),
        isTrue,
      );
    });
  });
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/views/zerotier/zt_strings.dart';
import 'package:path/path.dart' as p;

const String ztConfigFileName = 'zerotier.json';
const String ztPlanetFileName = 'zerotier-planet.custom';
const int ztPlanetMaxBytes = 8192;

const String ztModeClash = 'clash';
const String ztModeZerotier = 'zerotier';
const String ztModeCoexist = 'coexist';
const String ztModeClashOverZerotier = 'clash-over-zerotier';
const String ztDefaultRouteMode = ztModeCoexist;

final RegExp ztNwidRegExp = RegExp(r'^[0-9a-fA-F]{16}$');

String ztNormalizeRouteMode(String? value) {
  switch (value) {
    case ztModeClash:
    case ztModeZerotier:
    case ztModeClashOverZerotier:
      return value!;
    default:
      return ztDefaultRouteMode;
  }
}

bool ztIsNwidValid(String value) {
  return ztNwidRegExp.hasMatch(value.trim());
}

String? ztValidateNwid(String raw) {
  final value = raw.trim();
  if (value.isEmpty) {
    return null;
  }
  if (value.length != 16) {
    return ZtStrings.nwidLengthErrorText(value.length);
  }
  if (!ztNwidRegExp.hasMatch(value)) {
    return ZtStrings.nwidHexError;
  }
  return null;
}

List<String> ztNetworkIdsFromConfig(Map<String, dynamic> config) {
  final ids = <String>[];
  final seen = <String>{};
  void addId(Object? item) {
    if (item is! String) {
      return;
    }
    final value = item.trim().toLowerCase();
    if (value.isEmpty || !seen.add(value)) {
      return;
    }
    ids.add(value);
  }

  final rawList = config['network-ids'];
  if (rawList is List) {
    for (final item in rawList) {
      addId(item);
    }
  }
  addId(config['network-id']);
  return ids;
}

Future<List<int>> ztReadPlanetStream(Stream<List<int>> stream) async {
  final bytes = <int>[];
  await for (final chunk in stream.timeout(const Duration(seconds: 15))) {
    if (bytes.length + chunk.length > ztPlanetMaxBytes) {
      throw ZtStrings.planetTooLargeErrorText(ztPlanetMaxBytes);
    }
    bytes.addAll(chunk);
  }
  final error = ztValidatePlanetBytes(bytes);
  if (error != null) {
    throw error;
  }
  return bytes;
}

String? ztValidatePlanetBytes(List<int> bytes) {
  if (bytes.isEmpty) {
    return ZtStrings.planetEmptyError;
  }
  if (bytes.length > ztPlanetMaxBytes) {
    return ZtStrings.planetTooLargeErrorText(ztPlanetMaxBytes);
  }
  final first = bytes.first;
  if (first != 0x01) {
    final hex = first.toRadixString(16).padLeft(2, '0');
    return ZtStrings.planetHeaderErrorText(hex);
  }
  return null;
}

String? ztValidatePlanetUrl(String raw) {
  final value = raw.trim();
  if (value.isEmpty) {
    return ZtStrings.planetUrlRequiredError;
  }
  final uri = Uri.tryParse(value);
  if (uri == null ||
      !uri.hasScheme ||
      uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.host.isEmpty) {
    return ZtStrings.planetUrlInvalidError;
  }
  return null;
}

String ztMaskNetworkId(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    return trimmed;
  }
  if (trimmed.length <= 8) {
    return '****';
  }
  return '${trimmed.substring(0, 4)}…${trimmed.substring(trimmed.length - 4)}';
}

Map<String, dynamic> ztSanitizeConfig(Map<String, dynamic> config) {
  final mode = config['route-mode'];
  return {
    'networkCount': ztNetworkIdsFromConfig(config).length,
    'route-mode': ztNormalizeRouteMode(mode is String ? mode : null),
    'use-custom-planet': config['use-custom-planet'] == true,
  };
}

Future<Map<String, dynamic>> ztReadConfig(File file) async {
  try {
    if (await file.exists()) {
      final json = jsonDecode(await file.readAsString());
      if (json is Map<String, dynamic>) {
        return json;
      }
    }
  } catch (_) {
    return <String, dynamic>{};
  }
  return <String, dynamic>{};
}

Future<void> ztWriteFileAtomically(File file, List<int> bytes) async {
  final directory = file.parent;
  if (!await directory.exists()) {
    await directory.create(recursive: true);
  }
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final tempFile = File(
    p.join(directory.path, '.${p.basename(file.path)}.$stamp.tmp'),
  );
  try {
    await tempFile.writeAsBytes(bytes, flush: true);
    await tempFile.rename(file.path);
  } catch (_) {
    try {
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    } catch (_) {}
    rethrow;
  }
}

Future<void> ztUpdateConfig(
  File file,
  void Function(Map<String, dynamic> config) update,
) async {
  final config = await ztReadConfig(file);
  update(config);
  final legacy = config['network-id'];
  if (legacy is String && legacy.trim().isEmpty) {
    config.remove('network-id');
  }
  if (config.isEmpty) {
    if (await file.exists()) {
      await file.delete();
    }
    return;
  }
  final encoded = '${jsonEncode(config)}\n';
  await ztWriteFileAtomically(file, utf8.encode(encoded));
}

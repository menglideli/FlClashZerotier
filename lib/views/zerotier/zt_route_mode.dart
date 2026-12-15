import 'package:fl_clash/views/zerotier/zt_config_utils.dart';
import 'package:fl_clash/views/zerotier/zt_strings.dart';
import 'package:flutter/material.dart';

enum ZtRouteMode {
  clash(ztModeClash, Icons.swap_horiz),
  zerotier(ztModeZerotier, Icons.vpn_lock),
  coexist(ztModeCoexist, Icons.call_split),
  clashOverZerotier(ztModeClashOverZerotier, Icons.alt_route);

  final String value;
  final IconData icon;

  const ZtRouteMode(this.value, this.icon);

  static ZtRouteMode fromValue(String? value) {
    final normalized = ztNormalizeRouteMode(value);
    return ZtRouteMode.values.firstWhere(
      (item) => item.value == normalized,
      orElse: () => ZtRouteMode.coexist,
    );
  }

  String get label {
    switch (this) {
      case ZtRouteMode.clash:
        return ZtStrings.modeClashTitle;
      case ZtRouteMode.zerotier:
        return ZtStrings.modeZerotierTitle;
      case ZtRouteMode.coexist:
        return ZtStrings.modeCoexistTitle;
      case ZtRouteMode.clashOverZerotier:
        return ZtStrings.modeClashOverZerotierTitle;
    }
  }

  String get description {
    switch (this) {
      case ZtRouteMode.clash:
        return ZtStrings.modeClashDesc;
      case ZtRouteMode.zerotier:
        return ZtStrings.modeZerotierDesc;
      case ZtRouteMode.coexist:
        return ZtStrings.modeCoexistDesc;
      case ZtRouteMode.clashOverZerotier:
        return ZtStrings.modeClashOverZerotierDesc;
    }
  }

  String get shortLabel {
    switch (this) {
      case ZtRouteMode.clash:
        return ZtStrings.modeClashTitle;
      case ZtRouteMode.zerotier:
        return ZtStrings.modeZerotierTitle;
      case ZtRouteMode.coexist:
        return ZtStrings.modeCoexistTitle;
      case ZtRouteMode.clashOverZerotier:
        return ZtStrings.modeClashOverZerotierTitle;
    }
  }
}

enum ZtDiagramNode { phone, clash, zerotier, internet, intranet }

enum ZtDiagramLinkKind { primary, secondary, inactive }

class ZtDiagramLink {
  final ZtDiagramNode from;
  final ZtDiagramNode to;
  final ZtDiagramLinkKind kind;
  final bool dashed;

  const ZtDiagramLink({
    required this.from,
    required this.to,
    required this.kind,
    this.dashed = false,
  });
}

List<ZtDiagramLink> buildZtDiagramLinks(ZtRouteMode mode) {
  switch (mode) {
    case ZtRouteMode.clash:
      return const [
        ZtDiagramLink(
          from: ZtDiagramNode.phone,
          to: ZtDiagramNode.clash,
          kind: ZtDiagramLinkKind.primary,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.clash,
          to: ZtDiagramNode.internet,
          kind: ZtDiagramLinkKind.primary,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.phone,
          to: ZtDiagramNode.zerotier,
          kind: ZtDiagramLinkKind.inactive,
          dashed: true,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.zerotier,
          to: ZtDiagramNode.intranet,
          kind: ZtDiagramLinkKind.inactive,
          dashed: true,
        ),
      ];
    case ZtRouteMode.zerotier:
      return const [
        ZtDiagramLink(
          from: ZtDiagramNode.phone,
          to: ZtDiagramNode.zerotier,
          kind: ZtDiagramLinkKind.primary,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.zerotier,
          to: ZtDiagramNode.intranet,
          kind: ZtDiagramLinkKind.primary,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.zerotier,
          to: ZtDiagramNode.internet,
          kind: ZtDiagramLinkKind.secondary,
          dashed: true,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.phone,
          to: ZtDiagramNode.clash,
          kind: ZtDiagramLinkKind.inactive,
          dashed: true,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.clash,
          to: ZtDiagramNode.internet,
          kind: ZtDiagramLinkKind.inactive,
          dashed: true,
        ),
      ];
    case ZtRouteMode.coexist:
      return const [
        ZtDiagramLink(
          from: ZtDiagramNode.phone,
          to: ZtDiagramNode.clash,
          kind: ZtDiagramLinkKind.primary,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.clash,
          to: ZtDiagramNode.internet,
          kind: ZtDiagramLinkKind.primary,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.phone,
          to: ZtDiagramNode.zerotier,
          kind: ZtDiagramLinkKind.secondary,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.zerotier,
          to: ZtDiagramNode.intranet,
          kind: ZtDiagramLinkKind.secondary,
        ),
      ];
    case ZtRouteMode.clashOverZerotier:
      return const [
        ZtDiagramLink(
          from: ZtDiagramNode.phone,
          to: ZtDiagramNode.clash,
          kind: ZtDiagramLinkKind.primary,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.clash,
          to: ZtDiagramNode.internet,
          kind: ZtDiagramLinkKind.primary,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.clash,
          to: ZtDiagramNode.zerotier,
          kind: ZtDiagramLinkKind.secondary,
        ),
        ZtDiagramLink(
          from: ZtDiagramNode.zerotier,
          to: ZtDiagramNode.intranet,
          kind: ZtDiagramLinkKind.secondary,
        ),
      ];
  }
}

Set<ZtDiagramNode> activeZtDiagramNodes(ZtRouteMode mode) {
  final nodes = <ZtDiagramNode>{ZtDiagramNode.phone};
  for (final link in buildZtDiagramLinks(mode)) {
    if (link.kind != ZtDiagramLinkKind.inactive) {
      nodes.add(link.from);
      nodes.add(link.to);
    }
  }
  return nodes;
}

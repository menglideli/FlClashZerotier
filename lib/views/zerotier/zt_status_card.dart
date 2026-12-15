import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/zerotier_status.dart';
import 'package:fl_clash/views/zerotier/zt_route_mode.dart';
import 'package:fl_clash/views/zerotier/zt_strings.dart';
import 'package:flutter/material.dart';

class ZtStatusCard extends StatelessWidget {
  final ZeroTierStatus? status;
  final bool statusLoaded;
  final bool vpnRunning;
  final String fallbackRouteMode;
  final int configuredNetworkCount;
  final VoidCallback? onCopyNodeId;
  final VoidCallback? onRefresh;

  const ZtStatusCard({
    super.key,
    required this.status,
    required this.statusLoaded,
    required this.vpnRunning,
    required this.fallbackRouteMode,
    required this.configuredNetworkCount,
    this.onCopyNodeId,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final current = status;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.monitor_heart_outlined,
                  size: 20,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ZtStrings.statusTitle,
                    style: textTheme.titleMedium?.toSoftBold,
                  ),
                ),
                if (onRefresh != null)
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    tooltip: ZtStrings.refreshTooltip,
                    visualDensity: VisualDensity.compact,
                    onPressed: onRefresh,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (!statusLoaded)
              _buildMessageRow(
                context,
                icon: Icons.hourglass_top,
                text: ZtStrings.statusLoading,
              )
            else if (current == null)
              _buildMessageRow(
                context,
                icon: Icons.cloud_off_outlined,
                text: ZtStrings.statusUnavailable,
              )
            else
              _buildStatusContent(context, current),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageRow(
    BuildContext context, {
    required IconData icon,
    required String text,
  }) {
    final colorScheme = context.colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: context.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusContent(BuildContext context, ZeroTierStatus current) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final routeMode = ZtRouteMode.fromValue(
      current.routeMode.isEmpty ? fallbackRouteMode : current.routeMode,
    );
    final nodeId = current.nodeId.trim();
    final totalRoutes = current.networks.fold<int>(
      0,
      (sum, network) => sum + network.routes.length,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _ZtPill(
              icon: routeMode.icon,
              label: '${ZtStrings.routeModeLabel} · ${routeMode.label}',
              color: colorScheme.primary,
            ),
            _ZtPill(
              icon: vpnRunning ? Icons.check_circle_outline : Icons.pause_circle_outline,
              label: vpnRunning
                  ? ZtStrings.vpnRunningShort
                  : ZtStrings.vpnStoppedShort,
              color: vpnRunning
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            _ZtPill(
              icon: Icons.settings_suggest_outlined,
              label:
                  '${ZtStrings.engineLabel} · ${ztEngineStateLabel(current.engineState)}',
              color: current.running
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            if (current.customPlanet)
              _ZtPill(
                icon: Icons.public_outlined,
                label: ZtStrings.customPlanetActive,
                color: colorScheme.tertiary,
              ),
            if (current.networks.isNotEmpty)
              _ZtPill(
                icon: Icons.route_outlined,
                label: ZtStrings.routesCountText(totalRoutes),
                color: colorScheme.secondary,
              ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              Icons.fingerprint,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ZtStrings.nodeIdLabel,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    nodeId.isEmpty ? ZtStrings.nodeIdEmpty : nodeId,
                    style: textTheme.bodyMedium?.toSoftBold,
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy, size: 18),
              tooltip: ZtStrings.copyTooltip,
              visualDensity: VisualDensity.compact,
              onPressed: nodeId.isEmpty ? null : onCopyNodeId,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(
              Icons.settings_ethernet,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ZtStrings.portLabel,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    current.port > 0
                        ? '${current.port}'
                        : ZtStrings.portEmpty,
                    style: textTheme.bodyMedium?.toSoftBold,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (current.fallbackDirect) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: colorScheme.tertiaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: colorScheme.onTertiaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ZtStrings.fallbackDirectNote,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          '${ZtStrings.networksLabel} (${current.networks.length})',
          style: textTheme.titleSmall?.toSoftBold,
        ),
        const SizedBox(height: 8),
        if (current.networks.isEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ZtStrings.noActiveNetworks,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (configuredNetworkCount > 0) ...[
                const SizedBox(height: 4),
                Text(
                  ZtStrings.configuredNetworksHintText(configuredNetworkCount),
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          )
        else
          Column(
            children: [
              for (var index = 0; index < current.networks.length; index++) ...[
                _ZtNetworkStatusTile(network: current.networks[index]),
                if (index != current.networks.length - 1)
                  const SizedBox(height: 8),
              ],
            ],
          ),
      ],
    );
  }
}

String ztEngineStateLabel(String state) {
  switch (state.trim().toUpperCase()) {
    case 'RUNNING':
      return ZtStrings.engineRunning;
    case 'STARTING':
      return ZtStrings.engineStarting;
    case 'STOPPING':
      return ZtStrings.engineStopping;
    case 'STOPPED':
      return ZtStrings.engineStopped;
    default:
      return state.trim().isEmpty ? ZtStrings.engineUnknown : state;
  }
}

class _ZtNetworkStatusTile extends StatelessWidget {
  final ZeroTierNetworkStatus network;

  const _ZtNetworkStatusTile({super.key, required this.network});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final status = _resolveNetworkStatus(network, colorScheme);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  network.nwid,
                  style: textTheme.titleSmall?.toSoftBold,
                ),
              ),
              const SizedBox(width: 8),
              _ZtPill(
                icon: status.icon,
                label: status.label,
                color: status.color,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _ZtMetaChip(
                label: '${ZtStrings.macLabel} ${network.mac.isEmpty ? '—' : network.mac}',
              ),
              _ZtMetaChip(
                label: '${ZtStrings.mtuLabel} ${network.mtu > 0 ? network.mtu : '—'}',
              ),
              _ZtMetaChip(
                label: ZtStrings.routesCountText(network.routes.length),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            ZtStrings.assignedLabel,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          if (network.assigned.isEmpty)
            Text(
              ZtStrings.assignedEmpty,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final address in network.assigned)
                  _ZtMetaChip(label: address),
              ],
            ),
        ],
      ),
    );
  }
}

class _ZtNetworkStatusInfo {
  final String label;
  final Color color;
  final IconData icon;

  const _ZtNetworkStatusInfo({
    required this.label,
    required this.color,
    required this.icon,
  });
}

_ZtNetworkStatusInfo _resolveNetworkStatus(
  ZeroTierNetworkStatus network,
  ColorScheme colorScheme,
) {
  final name = network.statusName.trim().toUpperCase();
  switch (name) {
    case 'OK':
      return _ZtNetworkStatusInfo(
        label: ZtStrings.statusOk,
        color: colorScheme.primary,
        icon: Icons.check_circle_outline,
      );
    case 'REQUESTING_CONFIGURATION':
      return _ZtNetworkStatusInfo(
        label: ZtStrings.statusRequesting,
        color: colorScheme.secondary,
        icon: Icons.sync,
      );
    case 'AUTHENTICATION_REQUIRED':
      return _ZtNetworkStatusInfo(
        label: ZtStrings.statusWaitingAuth,
        color: colorScheme.tertiary,
        icon: Icons.hourglass_top,
      );
    case 'ACCESS_DENIED':
      return _ZtNetworkStatusInfo(
        label: ZtStrings.statusDenied,
        color: colorScheme.error,
        icon: Icons.block,
      );
    case 'NOT_FOUND':
      return _ZtNetworkStatusInfo(
        label: ZtStrings.statusNotFound,
        color: colorScheme.error,
        icon: Icons.search_off,
      );
    case 'PORT_ERROR':
      return _ZtNetworkStatusInfo(
        label: ZtStrings.statusPortError,
        color: colorScheme.error,
        icon: Icons.error_outline,
      );
    case 'CLIENT_TOO_OLD':
      return _ZtNetworkStatusInfo(
        label: ZtStrings.statusClientTooOld,
        color: colorScheme.tertiary,
        icon: Icons.system_update_alt,
      );
    default:
      return _ZtNetworkStatusInfo(
        label: ZtStrings.statusUnknown,
        color: colorScheme.outline,
        icon: Icons.help_outline,
      );
  }
}

class _ZtPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _ZtPill({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: context.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ZtMetaChip extends StatelessWidget {
  final String label;

  const _ZtMetaChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Text(
        label,
        style: context.textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

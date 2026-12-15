import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/views/zerotier/zt_route_diagram.dart';
import 'package:fl_clash/views/zerotier/zt_route_mode.dart';
import 'package:fl_clash/views/zerotier/zt_strings.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';

class ZtRouteModeSection extends StatelessWidget {
  final String selectedValue;
  final bool saving;
  final ValueChanged<ZtRouteMode> onSelect;

  const ZtRouteModeSection({
    super.key,
    required this.selectedValue,
    required this.saving,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final selected = ZtRouteMode.fromValue(selectedValue);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                ZtStrings.routeModeSectionTitle,
                style: textTheme.titleMedium?.toSoftBold,
              ),
            ),
            if (saving) ...[
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 6),
              Text(
                ZtStrings.saving,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          ZtStrings.routeModeSectionHint,
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        _ZtRoutePreview(mode: selected),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.hasBoundedWidth
                ? constraints.maxWidth
                : 360.0;
            final columns = width >= 620 ? 2 : 1;
            const spacing = 10.0;
            final cardWidth = columns == 1
                ? width
                : (width - spacing) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final mode in ZtRouteMode.values)
                  SizedBox(
                    width: cardWidth,
                    child: _ZtRouteModeCard(
                      mode: mode,
                      isSelected: mode == selected,
                      enabled: !saving,
                      onPressed: () => onSelect(mode),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ZtRoutePreview extends StatelessWidget {
  final ZtRouteMode mode;

  const _ZtRoutePreview({super.key, required this.mode});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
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
                Icon(mode.icon, size: 20, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ZtStrings.selectedPreviewTitle,
                    style: textTheme.titleMedium?.toSoftBold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    mode.label,
                    style: textTheme.labelMedium?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              mode.description,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              child: ZtRouteDiagram(mode: mode, large: true, animate: true),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                _ZtLegendItem(
                  color: colorScheme.primary,
                  label: ZtStrings.diagramLegendActive,
                ),
                _ZtLegendItem(
                  color: colorScheme.tertiary,
                  label: ZtStrings.diagramLegendSecondary,
                ),
                _ZtLegendItem(
                  color: colorScheme.outline,
                  label: ZtStrings.diagramLegendInactive,
                  dashed: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ZtLegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool dashed;

  const _ZtLegendItem({
    super.key,
    required this.color,
    required this.label,
    this.dashed = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 3,
          decoration: BoxDecoration(
            color: dashed ? color.withValues(alpha: 0.4) : color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: context.textTheme.bodySmall?.copyWith(
            color: context.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ZtRouteModeCard extends StatelessWidget {
  final ZtRouteMode mode;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onPressed;

  const _ZtRouteModeCard({
    super.key,
    required this.mode,
    required this.isSelected,
    required this.enabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final titleColor = isSelected
        ? colorScheme.onSecondaryContainer
        : colorScheme.onSurface;
    final descColor = isSelected
        ? colorScheme.onSecondaryContainer.withValues(alpha: 0.8)
        : colorScheme.onSurfaceVariant;
    final iconColor = isSelected
        ? colorScheme.onSecondaryContainer
        : colorScheme.primary;
    return CommonCard(
      key: ValueKey('zt_route_mode_${mode.value}'),
      isSelected: isSelected,
      padding: const EdgeInsets.all(12),
      onPressed: enabled ? onPressed : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(mode.icon, size: 20, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  mode.label,
                  style: textTheme.titleSmall?.copyWith(color: titleColor),
                ),
              ),
              if (isSelected)
                Icon(
                  Icons.check_circle,
                  size: 18,
                  color: colorScheme.onSecondaryContainer,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            mode.description,
            style: textTheme.bodySmall?.copyWith(color: descColor),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            decoration: BoxDecoration(
              color: isSelected
                  ? colorScheme.surface.withValues(alpha: 0.7)
                  : colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: ZtRouteDiagram(mode: mode, animate: isSelected),
          ),
        ],
      ),
    );
  }
}

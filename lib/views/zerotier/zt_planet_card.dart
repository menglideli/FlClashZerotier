import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/views/zerotier/zt_config_utils.dart';
import 'package:fl_clash/views/zerotier/zt_strings.dart';
import 'package:flutter/material.dart';

Future<String?> showZtPlanetUrlDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (context) => const _ZtPlanetUrlDialog(),
  );
}

class _ZtPlanetUrlDialog extends StatefulWidget {
  const _ZtPlanetUrlDialog({super.key});

  @override
  State<_ZtPlanetUrlDialog> createState() => _ZtPlanetUrlDialogState();
}

class _ZtPlanetUrlDialogState extends State<_ZtPlanetUrlDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return AlertDialog(
      title: const Text(ZtStrings.planetUrlDialogTitle),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.url,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          decoration: const InputDecoration(
            hintText: ZtStrings.planetUrlHint,
            border: OutlineInputBorder(),
            isDense: true,
          ),
          validator: (value) => ztValidatePlanetUrl(value ?? ''),
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(appLocalizations.cancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(appLocalizations.confirm),
        ),
      ],
    );
  }
}

class ZtPlanetCard extends StatelessWidget {
  final bool useCustomPlanet;
  final int planetFileSize;
  final bool busy;
  final String? busyLabel;
  final double? progress;
  final ValueChanged<bool> onToggle;
  final VoidCallback onImportFile;
  final VoidCallback onImportUrl;
  final VoidCallback onDelete;

  const ZtPlanetCard({
    super.key,
    required this.useCustomPlanet,
    required this.planetFileSize,
    required this.busy,
    required this.busyLabel,
    required this.progress,
    required this.onToggle,
    required this.onImportFile,
    required this.onImportUrl,
    required this.onDelete,
  });

  String get _statusText {
    if (planetFileSize < 0) {
      return ZtStrings.planetNotImported;
    }
    final suffix = useCustomPlanet
        ? ZtStrings.planetEnabledSuffix
        : ZtStrings.planetDisabledSuffix;
    return '${ZtStrings.planetImportedText(planetFileSize)}$suffix';
  }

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
                Icon(
                  Icons.public_outlined,
                  size: 20,
                  color: colorScheme.tertiary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ZtStrings.planetSectionTitle,
                    style: textTheme.titleMedium?.toSoftBold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              ZtStrings.planetSectionDesc,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ZtStrings.useCustomPlanet,
                        style: textTheme.bodyMedium?.toSoftBold,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _statusText,
                        style: textTheme.bodySmall?.copyWith(
                          color: planetFileSize >= 0 && useCustomPlanet
                              ? colorScheme.tertiary
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  value: useCustomPlanet,
                  onChanged: busy ? null : onToggle,
                ),
              ],
            ),
            if (busy) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 6),
              Text(
                busyLabel ?? ZtStrings.planetBusyFile,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : onImportFile,
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: const Text(ZtStrings.importFromFile),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : onImportUrl,
                  icon: const Icon(Icons.link, size: 18),
                  label: const Text(ZtStrings.importFromUrl),
                ),
                if (planetFileSize >= 0)
                  TextButton.icon(
                    onPressed: busy ? null : onDelete,
                    style: TextButton.styleFrom(
                      foregroundColor: colorScheme.error,
                    ),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text(ZtStrings.deletePlanet),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

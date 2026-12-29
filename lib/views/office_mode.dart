import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:fl_clash/views/access.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';

class OfficeModeView extends StatefulWidget {
  final App? client;

  const OfficeModeView({super.key, this.client});

  @override
  State<OfficeModeView> createState() => _OfficeModeViewState();
}

class _OfficeModeViewState extends State<OfficeModeView> {
  App get _client => widget.client ?? app!;
  late final AppLifecycleListener _listener;
  List<Package>? _apps;
  Set<String> _selected = {};
  bool _enabled = false;
  bool _granted = false;
  bool _paused = false;
  bool _saving = false;
  bool _failed = false;
  bool _system = false;
  String _query = '';
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _load);
    _load();
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_saving) return;
    final generation = ++_generation;
    try {
      final config = await _client.officeSettings();
      final packages = _apps ?? await _client.getPackages();
      if (!mounted || generation != _generation) return;
      final selected = (config['packages'] as List).cast<String>().toSet();
      setState(() {
        _enabled = config['enabled'] == true;
        _granted = config['granted'] == true;
        _paused = config['paused'] == true;
        _selected = selected;
        _apps = [...packages]
          ..sort((a, b) {
            final first = selected.contains(a.packageName);
            final second = selected.contains(b.packageName);
            if (first != second) return first ? -1 : 1;
            return a.label.toLowerCase().compareTo(b.label.toLowerCase());
          });
        _failed = false;
      });
    } catch (_) {
      if (mounted && generation == _generation) setState(() => _failed = true);
    }
  }

  Future<void> _save(bool enabled, Set<String> selected) async {
    if (_saving) return;
    _generation++;
    setState(() => _saving = true);
    try {
      await _client.setOfficeSettings(enabled, selected);
      if (!mounted) return;
      setState(() {
        _enabled = enabled;
        _selected = selected;
        _failed = false;
        if (!enabled || selected.isEmpty) _paused = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _grant() async {
    try {
      if (await _client.openUsageAccess()) return;
    } catch (_) {}
    if (mounted) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final packages = _apps?.where((p) {
      if (!_system && p.system && !_selected.contains(p.packageName)) {
        return false;
      }
      return p.label.toLowerCase().contains(_query) ||
          p.packageName.toLowerCase().contains(_query);
    }).toList();
    final status = !_enabled
        ? l.officeDisabled
        : !_granted
        ? l.officeAccess
        : _selected.isEmpty
        ? l.officeChoose
        : _paused
        ? l.officePaused
        : l.selectedCountTitle(_selected.length);
    return CommonScaffold(
      title: l.officeMode,
      isLoading: _saving || (_apps == null && !_failed),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            if (_failed)
              SliverToBoxAdapter(
                child: ListTile(
                  title: Text(l.officeError),
                  leading: const Icon(Icons.refresh),
                  onTap: _load,
                ),
              ),
            if (packages != null) ...[
              SliverToBoxAdapter(
                child: SwitchListTile(
                  title: Text(l.officeMode),
                  subtitle: Text(status),
                  value: _enabled,
                  onChanged: _saving ? null : (v) => _save(v, _selected),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    l.officeModeHint,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ),
              if (!_granted)
                SliverToBoxAdapter(
                  child: ListTile(
                    leading: const Icon(Icons.admin_panel_settings_outlined),
                    title: Text(l.officeAccess),
                    subtitle: Text(l.officeAccessDesc),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _grant,
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                sliver: SliverToBoxAdapter(
                  child: TextField(
                    onChanged: (value) =>
                        setState(() => _query = value.trim().toLowerCase()),
                    decoration: InputDecoration(
                      hintText: l.search,
                      prefixIcon: const Icon(Icons.search),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: CheckboxListTile(
                  title: Text(l.systemApp),
                  secondary: Text(l.selectedCountTitle(_selected.length)),
                  value: _system,
                  onChanged: (v) => setState(() => _system = v ?? false),
                ),
              ),
              if (packages.isEmpty)
                SliverToBoxAdapter(child: Center(child: Text(l.noData))),
              SliverList.builder(
                itemCount: packages.length,
                itemBuilder: (_, index) {
                  final package = packages[index];
                  final name = package.packageName;
                  return PackageListItem(
                    key: ValueKey(name),
                    package: package,
                    value: _selected.contains(name),
                    onChanged: (value) {
                      final selected = {..._selected};
                      if (value == true) {
                        selected.add(name);
                      } else {
                        selected.remove(name);
                      }
                      _save(_enabled, selected);
                    },
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

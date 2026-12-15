import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/zerotier_status.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/zerotier.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/zerotier/zt_config_utils.dart';
import 'package:fl_clash/views/zerotier/zt_diagnostics.dart';
import 'package:fl_clash/views/zerotier/zt_planet_card.dart';
import 'package:fl_clash/views/zerotier/zt_route_mode.dart';
import 'package:fl_clash/views/zerotier/zt_route_section.dart';
import 'package:fl_clash/views/zerotier/zt_status_card.dart';
import 'package:fl_clash/views/zerotier/zt_strings.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

class ZeroTierView extends ConsumerStatefulWidget {
  const ZeroTierView({super.key});

  @override
  ConsumerState<ZeroTierView> createState() => _ZeroTierViewState();
}

class _NwidEntry {
  _NwidEntry({
    required this.id,
    required String initialValue,
    this.savedValue,
  }) : controller = TextEditingController(text: initialValue);

  final int id;
  final TextEditingController controller;
  String? savedValue;
  String? error;
}

class _ZeroTierViewState extends ConsumerState<ZeroTierView>
    with WidgetsBindingObserver {
  static const Duration _pollInterval = Duration(seconds: 3);
  static const Duration _nwidDebounce = Duration(milliseconds: 700);

  final List<_NwidEntry> _nwidEntries = [];
  int _entrySeq = 0;

  bool _loading = true;
  bool _disposing = false;
  String? _loadError;
  Timer? _pollTimer;
  bool _polling = false;
  bool _isForeground = true;
  ZeroTierStatus? _status;
  bool _statusLoaded = false;

  String _routeMode = ztDefaultRouteMode;
  bool _routeSaving = false;
  String? _routeSaveError;
  String? _routeSaveFeedback;

  List<String> _savedNetworkIds = [];
  bool _pendingNwidSave = false;
  Timer? _debounce;
  String? _nwidSaveError;
  String? _nwidSaveFeedback;

  bool _useCustomPlanet = false;
  bool _appliedUseCustomPlanet = false;
  bool _planetFileDirty = false;
  int _planetFileSize = -1;
  bool _planetBusy = false;
  String? _planetBusyLabel;
  double? _planetProgress;

  bool _restarting = false;
  String? _restartError;

  bool _diagnosticsBusy = false;
  String? _diagnosticsFeedback;
  String? _diagnosticsPath;

  Future<void> _configWriteTail = Future<void>.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    _isForeground =
        lifecycleState == null || lifecycleState == AppLifecycleState.resumed;
    _startPolling();
    unawaited(_load());
    unawaited(_refreshStatus());
  }

  @override
  void dispose() {
    _disposing = true;
    WidgetsBinding.instance.removeObserver(this);
    _isForeground = false;
    _pollTimer?.cancel();
    _pollTimer = null;
    _debounce?.cancel();
    _debounce = null;
    unawaited(_flushPendingNwidSave());
    for (final entry in _nwidEntries) {
      entry.controller.dispose();
    }
    _nwidEntries.clear();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _isForeground = true;
      _startPolling();
      unawaited(_refreshStatus());
      return;
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _isForeground = false;
      _pollTimer?.cancel();
      _pollTimer = null;
      unawaited(_flushPendingNwidSave());
    }
  }

  Future<File> _configFile() async {
    final homeDir = await appPath.homeDirPath;
    return File(p.join(homeDir, ztConfigFileName));
  }

  Future<File> _planetFile() async {
    final homeDir = await appPath.homeDirPath;
    return File(p.join(homeDir, ztPlanetFileName));
  }

  Future<void> _enqueueConfigWrite(Future<void> Function() action) {
    final result = _configWriteTail.then((_) => action());
    _configWriteTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return result;
  }

  Future<void> _load() async {
    try {
      final config = await ztReadConfig(await _configFile());
      final ids = ztNetworkIdsFromConfig(config);
      final planetFile = await _planetFile();
      final planetSize = await planetFile.exists()
          ? await planetFile.length()
          : -1;
      final rawRouteMode = config['route-mode'];
      final rawCustomPlanet = config['use-custom-planet'];
      final loadedUseCustomPlanet =
          rawCustomPlanet is bool ? rawCustomPlanet : false;
      if (!mounted) {
        return;
      }
      _replaceEntries(ids);
      setState(() {
        _routeMode = ztNormalizeRouteMode(
          rawRouteMode is String ? rawRouteMode : null,
        );
        _useCustomPlanet = loadedUseCustomPlanet;
        _appliedUseCustomPlanet = loadedUseCustomPlanet;
        _planetFileDirty = false;
        _planetFileSize = planetSize;
        _savedNetworkIds = List<String>.from(ids);
        _loading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _loadError = ZtStrings.loadFailed(error);
      });
    }
  }

  void _replaceEntries(List<String> ids) {
    for (final entry in _nwidEntries) {
      entry.controller.dispose();
    }
    _nwidEntries.clear();
    for (final id in ids) {
      _nwidEntries.add(
        _NwidEntry(
          id: _entrySeq++,
          initialValue: id,
          savedValue: id.toLowerCase(),
        ),
      );
    }
    if (_nwidEntries.isEmpty) {
      _nwidEntries.add(_NwidEntry(id: _entrySeq++, initialValue: ''));
    }
  }

  void _startPolling() {
    if (_pollTimer != null) {
      return;
    }
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      if (!mounted || !_isForeground) {
        return;
      }
      unawaited(_refreshStatus());
    });
  }

  Future<void> _refreshStatus() async {
    if (_polling) {
      return;
    }
    _polling = true;
    try {
      final status = await fetchZeroTierStatus();
      if (!mounted) {
        return;
      }
      setState(() {
        _status = status;
        _statusLoaded = true;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _status = null;
        _statusLoaded = true;
      });
    } finally {
      _polling = false;
    }
  }

  bool get _planetRestartNeeded {
    if (_useCustomPlanet != _appliedUseCustomPlanet) {
      return true;
    }
    return _useCustomPlanet && _planetFileDirty;
  }

  bool get _isConfigDirty {
    if (_planetRestartNeeded) {
      return true;
    }
    final status = _status;
    if (status == null) {
      return false;
    }
    if (status.routeMode != _routeMode) {
      return true;
    }
    final expectActive = _routeMode != ztModeClash;
    final saved = expectActive
        ? _savedNetworkIds.map((id) => id.toLowerCase()).toSet()
        : <String>{};
    final active = status.networks
        .map((network) => network.nwid.toLowerCase())
        .toSet();
    if (saved.length != active.length) {
      return true;
    }
    return !saved.containsAll(active);
  }

  Future<void> _selectRouteMode(ZtRouteMode mode) async {
    if (_routeMode == mode.value || _routeSaving) {
      return;
    }
    final previous = _routeMode;
    setState(() {
      _routeMode = mode.value;
      _routeSaving = true;
      _routeSaveError = null;
      _routeSaveFeedback = null;
    });
    try {
      await _enqueueConfigWrite(() async {
        final file = await _configFile();
        await ztUpdateConfig(file, (config) {
          config['route-mode'] = mode.value;
        });
      });
      if (!mounted) {
        return;
      }
      setState(() {
        _routeSaving = false;
        _routeSaveFeedback = ZtStrings.savedRestartHint;
      });
      unawaited(_refreshStatus());
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _routeMode = previous;
        _routeSaving = false;
        _routeSaveError = ZtStrings.saveFailed(error);
      });
    }
  }

  void _updateNwidErrors() {
    final seen = <String>{};
    for (final entry in _nwidEntries) {
      final raw = entry.controller.text.trim();
      if (raw.isEmpty) {
        entry.error = null;
        continue;
      }
      final formatError = ztValidateNwid(raw);
      if (formatError != null) {
        entry.error = formatError;
        continue;
      }
      final normalized = raw.toLowerCase();
      if (!seen.add(normalized)) {
        entry.error = ZtStrings.nwidDuplicateError;
      } else {
        entry.error = null;
      }
    }
  }

  List<String> _collectNetworkIds(Map<_NwidEntry, String> updates) {
    final ids = <String>[];
    final seen = <String>{};
    for (final entry in _nwidEntries) {
      final raw = entry.controller.text.trim();
      if (raw.isEmpty) {
        continue;
      }
      if (entry.error != null) {
        final previous = entry.savedValue;
        if (previous != null &&
            previous.isNotEmpty &&
            seen.add(previous.toLowerCase())) {
          ids.add(previous.toLowerCase());
        }
        continue;
      }
      final normalized = raw.toLowerCase();
      if (seen.add(normalized)) {
        ids.add(normalized);
        updates[entry] = normalized;
      }
    }
    return ids;
  }

  bool _sameNetworkIds(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) {
        return false;
      }
    }
    return true;
  }

  void _scheduleNwidSave() {
    _pendingNwidSave = true;
    _debounce?.cancel();
    _debounce = Timer(_nwidDebounce, () {
      _debounce = null;
      unawaited(_flushPendingNwidSave());
    });
  }

  Future<void> _flushPendingNwidSave() async {
    if (!_pendingNwidSave) {
      return;
    }
    _pendingNwidSave = false;
    _debounce?.cancel();
    _debounce = null;
    _updateNwidErrors();
    final updates = <_NwidEntry, String>{};
    final ids = _collectNetworkIds(updates);
    final changed = !_sameNetworkIds(ids, _savedNetworkIds);
    if (!changed) {
      updates.forEach((entry, value) {
        entry.savedValue = value;
      });
      return;
    }
    if (mounted && !_disposing) {
      setState(() {});
    }
    try {
      await _enqueueConfigWrite(() async {
        final file = await _configFile();
        await ztUpdateConfig(file, (config) {
          config.remove('network-id');
          if (ids.isEmpty) {
            config.remove('network-ids');
          } else {
            config['network-ids'] = ids;
          }
        });
      });
      _savedNetworkIds = List<String>.from(ids);
      updates.forEach((entry, value) {
        entry.savedValue = value;
      });
      if (mounted && !_disposing) {
        setState(() {
          _nwidSaveError = null;
          _nwidSaveFeedback = ids.isEmpty
              ? ZtStrings.savedDisabled
              : ZtStrings.savedNetworksText(ids.length);
        });
        unawaited(_refreshStatus());
      }
    } catch (error) {
      if (mounted && !_disposing) {
        setState(() {
          _nwidSaveError = ZtStrings.saveFailed(error);
        });
      }
    }
  }

  void _onNwidChanged(_NwidEntry entry) {
    setState(() {
      _updateNwidErrors();
      _nwidSaveError = null;
      _nwidSaveFeedback = null;
    });
    _scheduleNwidSave();
  }

  void _addNwid() {
    setState(() {
      _nwidEntries.add(_NwidEntry(id: _entrySeq++, initialValue: ''));
    });
  }

  void _removeNwid(_NwidEntry entry) {
    final index = _nwidEntries.indexWhere((item) => identical(item, entry));
    if (index == -1) {
      return;
    }
    _debounce?.cancel();
    _debounce = null;
    setState(() {
      _nwidEntries.removeAt(index);
      if (_nwidEntries.isEmpty) {
        _nwidEntries.add(_NwidEntry(id: _entrySeq++, initialValue: ''));
      }
      _updateNwidErrors();
      _nwidSaveError = null;
      _nwidSaveFeedback = null;
    });
    entry.controller.dispose();
    _pendingNwidSave = true;
    unawaited(_flushPendingNwidSave());
  }

  Future<void> _installPlanetBytes(Uint8List bytes) async {
    final error = ztValidatePlanetBytes(bytes);
    if (error != null) {
      throw error;
    }
    final planetFile = await _planetFile();
    final hadPlanetFile = await planetFile.exists();
    final previousBytes = hadPlanetFile ? await planetFile.readAsBytes() : null;
    await ztWriteFileAtomically(planetFile, bytes);
    try {
      await _enqueueConfigWrite(() async {
        final file = await _configFile();
        await ztUpdateConfig(file, (config) {
          config['use-custom-planet'] = true;
        });
      });
    } catch (_) {
      try {
        if (previousBytes != null) {
          await ztWriteFileAtomically(planetFile, previousBytes);
        } else {
          await planetFile.safeDelete();
        }
      } catch (_) {}
      rethrow;
    }
    _useCustomPlanet = true;
    _planetFileDirty = true;
    _planetFileSize = bytes.length;
  }

  Future<void> _toggleCustomPlanet(bool value) async {
    if (_planetBusy) {
      return;
    }
    if (!value) {
      try {
        await _enqueueConfigWrite(() async {
          final file = await _configFile();
          await ztUpdateConfig(file, (config) {
            config['use-custom-planet'] = false;
          });
        });
        if (!mounted) {
          return;
        }
        setState(() {
          _useCustomPlanet = false;
        });
        unawaited(_refreshStatus());
      } catch (error) {
        if (mounted) {
          globalState.showMessage(
            title: ZtStrings.planetDialogTitle,
            message: TextSpan(text: ZtStrings.saveFailed(error)),
          );
        }
      }
      return;
    }
    if (_planetFileSize < 0) {
      globalState.showMessage(
        title: ZtStrings.planetDialogTitle,
        message: const TextSpan(text: ZtStrings.planetNeedFile),
      );
      return;
    }
    try {
      await _enqueueConfigWrite(() async {
        final file = await _configFile();
        await ztUpdateConfig(file, (config) {
          config['use-custom-planet'] = true;
        });
      });
      if (!mounted) {
        return;
      }
      setState(() {
        _useCustomPlanet = true;
      });
      unawaited(_refreshStatus());
    } catch (error) {
      if (mounted) {
        globalState.showMessage(
          title: ZtStrings.planetDialogTitle,
          message: TextSpan(text: ZtStrings.saveFailed(error)),
        );
      }
    }
  }

  Future<void> _importPlanetFromFile() async {
    if (_planetBusy) {
      return;
    }
    setState(() {
      _planetBusy = true;
      _planetBusyLabel = ZtStrings.planetBusyFile;
      _planetProgress = null;
    });
    try {
      final platformFile = await picker.pickerFile();
      if (!mounted || platformFile == null) {
        return;
      }
      setState(() {
        _planetBusyLabel = ZtStrings.planetBusySave;
      });
      final bytes = await platformFile.readBytes();
      if (!mounted) {
        return;
      }
      await _installPlanetBytes(bytes);
      if (!mounted) {
        return;
      }
      globalState.showMessage(
        title: ZtStrings.planetDialogTitle,
        message: TextSpan(
          text: ZtStrings.planetImportSuccessText(bytes.length),
        ),
      );
      unawaited(_refreshStatus());
    } catch (error) {
      if (mounted) {
        globalState.showMessage(
          title: ZtStrings.planetDialogTitle,
          message: TextSpan(
            text: ZtStrings.planetImportFailed(error),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _planetBusy = false;
          _planetBusyLabel = null;
          _planetProgress = null;
        });
      }
    }
  }

  Future<void> _importPlanetFromUrl() async {
    if (_planetBusy) {
      return;
    }
    final url = await showZtPlanetUrlDialog(context);
    if (!mounted || url == null || url.trim().isEmpty) {
      return;
    }
    final validationError = ztValidatePlanetUrl(url);
    if (validationError != null) {
      globalState.showMessage(
        title: ZtStrings.planetDialogTitle,
        message: TextSpan(text: validationError),
      );
      return;
    }
    setState(() {
      _planetBusy = true;
      _planetBusyLabel = ZtStrings.planetBusyUrl;
      _planetProgress = null;
    });
    try {
      final response = await request.dio.get<Uint8List>(
        url.trim(),
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 15),
          sendTimeout: const Duration(seconds: 10),
        ),
        onReceiveProgress: (received, total) {
          if (!mounted || total <= 0) {
            return;
          }
          final next = (received / total).clamp(0.0, 1.0).toDouble();
          setState(() {
            _planetProgress = next;
            _planetBusyLabel = ZtStrings.planetUrlProgressText(
              (next * 100).round(),
            );
          });
        },
      );
      final bytes = response.data;
      if (!mounted) {
        return;
      }
      if (bytes == null || bytes.isEmpty) {
        throw ZtStrings.planetDownloadEmpty;
      }
      setState(() {
        _planetBusyLabel = ZtStrings.planetBusySave;
      });
      await _installPlanetBytes(bytes);
      if (!mounted) {
        return;
      }
      globalState.showMessage(
        title: ZtStrings.planetDialogTitle,
        message: TextSpan(
          text: ZtStrings.planetImportSuccessText(bytes.length),
        ),
      );
      unawaited(_refreshStatus());
    } catch (error) {
      if (mounted) {
        globalState.showMessage(
          title: ZtStrings.planetDialogTitle,
          message: TextSpan(
            text: ZtStrings.planetImportFailed(error),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _planetBusy = false;
          _planetBusyLabel = null;
          _planetProgress = null;
        });
      }
    }
  }

  Future<void> _removePlanet() async {
    if (_planetBusy) {
      return;
    }
    final result = await globalState.showMessage(
      title: ZtStrings.planetDialogTitle,
      message: const TextSpan(text: ZtStrings.planetDeleteConfirm),
    );
    if (!mounted || result != true) {
      return;
    }
    try {
      final previousUseCustomPlanet = _useCustomPlanet;
      await _enqueueConfigWrite(() async {
        final configFile = await _configFile();
        await ztUpdateConfig(configFile, (config) {
          config['use-custom-planet'] = false;
        });
      });
      final file = await _planetFile();
      try {
        await file.safeDelete();
      } catch (_) {
        if (previousUseCustomPlanet) {
          var restored = true;
          try {
            await _enqueueConfigWrite(() async {
              final configFile = await _configFile();
              await ztUpdateConfig(configFile, (config) {
                config['use-custom-planet'] = true;
              });
            });
          } catch (_) {
            restored = false;
          }
          if (!restored && mounted) {
            setState(() {
              _useCustomPlanet = false;
            });
          }
        }
        rethrow;
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _planetFileSize = -1;
        _useCustomPlanet = false;
        _planetFileDirty = false;
      });
      globalState.showMessage(
        title: ZtStrings.planetDialogTitle,
        message: const TextSpan(text: ZtStrings.planetDeleteSuccess),
      );
      unawaited(_refreshStatus());
    } catch (error) {
      if (mounted) {
        globalState.showMessage(
          title: ZtStrings.planetDialogTitle,
          message: TextSpan(
            text: ZtStrings.planetDeleteFailed(error),
          ),
        );
      }
    }
  }

  Future<void> _handleRestart() async {
    if (_restarting) {
      return;
    }
    await _flushPendingNwidSave();
    if (!mounted) {
      return;
    }
    setState(() {
      _restarting = true;
      _restartError = null;
    });
    try {
      final setupAction = ref.read(setupActionProvider.notifier);
      final wasRunning = ref.read(isStartProvider);
      final initialize = !ref.read(initProvider);
      if (wasRunning) {
        await setupAction.setRunning(false);
      }
      await setupAction.setRunning(true, initialize: initialize);
      if (!mounted) {
        return;
      }
      setState(() {
        _restarting = false;
        _appliedUseCustomPlanet = _useCustomPlanet;
        _planetFileDirty = false;
      });
      context.showSnackBar(ZtStrings.restartRequested);
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (mounted) {
        unawaited(_refreshStatus());
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _restarting = false;
        _restartError = ZtStrings.restartFailed(error);
      });
    }
  }

  Future<String> _buildDiagnosticsText() async {
    final config = await ztReadConfig(await _configFile());
    return buildZtDiagnosticsJson(
      config: config,
      status: _status,
      planetFileSize: _planetFileSize,
      planetEnabled: _useCustomPlanet,
      generatedAt: DateTime.now(),
    );
  }

  Future<void> _copyDiagnostics() async {
    if (_diagnosticsBusy) {
      return;
    }
    setState(() {
      _diagnosticsBusy = true;
      _diagnosticsFeedback = null;
    });
    try {
      final text = await _buildDiagnosticsText();
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) {
        return;
      }
      setState(() {
        _diagnosticsBusy = false;
        _diagnosticsPath = null;
        _diagnosticsFeedback = ZtStrings.diagnosticsCopied;
      });
      context.showSnackBar(ZtStrings.diagnosticsCopied);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _diagnosticsBusy = false;
        _diagnosticsFeedback = ZtStrings.diagnosticsFailed(error);
      });
    }
  }

  Future<void> _exportDiagnostics() async {
    if (_diagnosticsBusy) {
      return;
    }
    setState(() {
      _diagnosticsBusy = true;
      _diagnosticsFeedback = null;
    });
    try {
      final text = await _buildDiagnosticsText();
      final homePath = await appPath.homeDirPath;
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-');
      final path = p.join(homePath, 'zerotier-diagnostics-$stamp.json');
      await ztWriteFileAtomically(File(path), utf8.encode(text));
      if (!mounted) {
        return;
      }
      final message = ZtStrings.diagnosticsExportedText(path);
      setState(() {
        _diagnosticsBusy = false;
        _diagnosticsPath = path;
        _diagnosticsFeedback = message;
      });
      context.showSnackBar(message);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _diagnosticsBusy = false;
        _diagnosticsFeedback = ZtStrings.diagnosticsFailed(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isStart = ref.watch(isStartProvider);
    final theme = Theme.of(context);
    final dirty = _isConfigDirty;
    return BaseScaffold(
      title: ZtStrings.pageTitle,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              ZtStrings.intro,
              style: theme.textTheme.bodySmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: ZtStatusCard(
              status: _status,
              statusLoaded: _statusLoaded,
              vpnRunning: isStart,
              fallbackRouteMode: _routeMode,
              configuredNetworkCount: _savedNetworkIds.length,
              onCopyNodeId: () {
                final nodeId = _status?.nodeId.trim() ?? '';
                if (nodeId.isEmpty) {
                  return;
                }
                unawaited(Clipboard.setData(ClipboardData(text: nodeId)));
                context.showSnackBar(ZtStrings.copiedNodeId);
              },
              onRefresh: () => unawaited(_refreshStatus()),
            ),
          ),
          if (dirty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _buildRestartBanner(context, isStart),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: LinearProgressIndicator(),
            ),
          if (_loadError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(
                _loadError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          if (!_loading) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: ZtRouteModeSection(
                selectedValue: _routeMode,
                saving: _routeSaving,
                onSelect: _selectRouteMode,
              ),
            ),
            if (_routeSaveError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  _routeSaveError!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              )
            else if (_routeSaveFeedback != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  _routeSaveFeedback!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: _buildNetworkSection(context),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: ZtPlanetCard(
                useCustomPlanet: _useCustomPlanet,
                planetFileSize: _planetFileSize,
                busy: _planetBusy,
                busyLabel: _planetBusyLabel,
                progress: _planetProgress,
                onToggle: _toggleCustomPlanet,
                onImportFile: () => unawaited(_importPlanetFromFile()),
                onImportUrl: () => unawaited(_importPlanetFromUrl()),
                onDelete: () => unawaited(_removePlanet()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: _buildHelpCard(context),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: _buildDiagnosticsCard(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRestartBanner(BuildContext context, bool isRunning) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final actionLabel = isRunning
        ? ZtStrings.restartVpn
        : ZtStrings.startVpnToApply;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.tertiaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.tertiary.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.restart_alt,
                size: 20,
                color: colorScheme.onTertiaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ZtStrings.restartBannerTitle,
                      style: textTheme.titleSmall?.copyWith(
                        color: colorScheme.onTertiaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ZtStrings.restartBannerBody,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onTertiaryContainer
                            .withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_restartError != null) ...[
            const SizedBox(height: 8),
            Text(
              _restartError!,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _restarting ? null : () => unawaited(_handleRestart()),
              icon: _restarting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.restart_alt, size: 18),
              label: Text(
                _restarting ? ZtStrings.restarting : actionLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNetworkSection(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    final feedback = _nwidSaveError ?? _nwidSaveFeedback;
    final isError = _nwidSaveError != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ZtStrings.networkSectionTitle,
          style: textTheme.titleMedium?.toSoftBold,
        ),
        const SizedBox(height: 4),
        Text(
          ZtStrings.networkSectionDesc,
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        for (final entry in _nwidEntries) ...[
          _buildNwidRow(context, entry),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _addNwid,
              icon: const Icon(Icons.add, size: 18),
              label: const Text(ZtStrings.addNetwork),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                feedback ??
                    '${ZtStrings.nwidAutosaveHint} · ${ZtStrings.nwidClearedHint}',
                style: textTheme.bodySmall?.copyWith(
                  color: isError
                      ? colorScheme.error
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNwidRow(BuildContext context, _NwidEntry entry) {
    final colorScheme = context.colorScheme;
    final hasError = entry.error != null;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: hasError
          ? colorScheme.errorContainer.withValues(alpha: 0.25)
          : colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: hasError
              ? colorScheme.error.withValues(alpha: 0.6)
              : colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Icon(
                    Icons.lan_outlined,
                    size: 20,
                    color: hasError
                        ? colorScheme.error
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    key: ValueKey('zt_nwid_field_${entry.id}'),
                    controller: entry.controller,
                    keyboardType: TextInputType.text,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: context.textTheme.bodyMedium,
                    decoration: InputDecoration(
                      hintText: ZtStrings.nwidHint,
                      isDense: true,
                      errorText: entry.error,
                      errorMaxLines: 2,
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (_) => _onNwidChanged(entry),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: ZtStrings.removeRowTooltip,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _removeNwid(entry),
                ),
              ],
            ),
            if (hasError &&
                entry.savedValue != null &&
                entry.savedValue!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 30, top: 2, bottom: 2),
                child: Text(
                  ZtStrings.nwidKeepSavedHint,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHelpCard(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textTheme = context.textTheme;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          shape: const Border(),
          collapsedShape: const Border(),
          leading: Icon(
            Icons.help_outline,
            size: 20,
            color: colorScheme.primary,
          ),
          title: Text(
            ZtStrings.usageStepsTitle,
            style: textTheme.titleMedium?.toSoftBold,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final step in ZtStrings.usageSteps)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  step,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiagnosticsCard(BuildContext context) {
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
                  Icons.assignment_outlined,
                  size: 20,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ZtStrings.diagnosticsTitle,
                    style: textTheme.titleMedium?.toSoftBold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              ZtStrings.diagnosticsDesc,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _diagnosticsBusy
                      ? null
                      : () => unawaited(_copyDiagnostics()),
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text(ZtStrings.copyDiagnostics),
                ),
                OutlinedButton.icon(
                  onPressed: _diagnosticsBusy
                      ? null
                      : () => unawaited(_exportDiagnostics()),
                  icon: const Icon(Icons.save_alt, size: 18),
                  label: const Text(ZtStrings.exportDiagnostics),
                ),
                if (_diagnosticsBusy) ...[
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  Text(
                    ZtStrings.diagnosticsExporting,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
            if (_diagnosticsFeedback != null) ...[
              const SizedBox(height: 10),
              SelectableText(
                _diagnosticsFeedback!,
                style: textTheme.bodySmall?.copyWith(
                  color: _diagnosticsFeedback!.startsWith(
                        ZtStrings.diagnosticsFailedPrefix,
                      )
                      ? colorScheme.error
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (_diagnosticsPath != null) ...[
              const SizedBox(height: 4),
              Text(
                _diagnosticsPath!,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

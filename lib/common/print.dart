import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/state.dart';

class CommonPrint {
  static CommonPrint? _instance;

  CommonPrint._internal();

  factory CommonPrint() {
    _instance ??= CommonPrint._internal();
    return _instance!;
  }

  static final _uri = RegExp(r'\b[a-z][a-z0-9+.\-]*://\S+', caseSensitive: false);

  void log(String? text, {LogLevel logLevel = LogLevel.info}) {
    final safe = (text ?? '').replaceAll(_uri, '<url>');
    final payload = '[APP] $safe';
    if (!globalState.isAttach) {
      return;
    }
    globalState.container
        .read(logsProvider.notifier)
        .add(Log.app(payload).copyWith(logLevel: logLevel));
  }
}

final commonPrint = CommonPrint();

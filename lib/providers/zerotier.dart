import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/models/zerotier_status.dart';

Future<ZeroTierStatus?> fetchZeroTierStatus() async {
  try {
    return await coreController.getZeroTierStatus();
  } catch (_) {
    return null;
  }
}

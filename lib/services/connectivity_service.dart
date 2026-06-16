import 'package:connectivity_plus/connectivity_plus.dart';

import 'api_client.dart';

/// Decides whether the app should talk to the backend or use the offline mirror.
///
/// IMPORTANT: "online" here means **the backend API is reachable** — NOT merely
/// "the phone has internet". This is what makes a local hotspot/LAN setup work:
/// when the phone shares a hotspot to the laptop (with no real internet), the
/// phone can still reach the backend, so we use the real PostgreSQL data instead
/// of the SQLite cache. We only fall back to SQLite when the server can't be
/// reached at all.
class ConnectivityService {
  final Connectivity _connectivity = Connectivity();
  final ApiClient _api;

  ConnectivityService(this._api);

  /// True when the configured backend responds (real data available), false
  /// when it can't be reached (use the SQLite mirror).
  Future<bool> isOnline() => _api.ping();

  /// Re-probe the backend whenever the network type changes (e.g. the phone
  /// joins/leaves the hotspot), so listeners can refresh / trigger a sync.
  Stream<bool> get onStatusChange =>
      _connectivity.onConnectivityChanged.asyncMap((_) => _api.ping());
}

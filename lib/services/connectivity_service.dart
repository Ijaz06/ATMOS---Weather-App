import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

class ConnectivityService {
  final Connectivity _connectivity;

  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  /// Emits `true` when at least one network interface is available, `false`
  /// when completely offline.
  Stream<bool> get onOnlineChanged {
    return _connectivity.onConnectivityChanged
        .map(_hasConnection)
        .distinct();
  }

  Future<bool> isOnline() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return _hasConnection(results);
    } catch (_) {
      // Assume online if plugin is unavailable so requests can still run.
      return true;
    }
  }

  static bool _hasConnection(List<ConnectivityResult> results) {
    if (results.isEmpty) return false;
    return results.any((result) => result != ConnectivityResult.none);
  }
}

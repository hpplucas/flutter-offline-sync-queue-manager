import 'dart:async';

import '../ports/connectivity_monitor.dart';

/// In-memory [ConnectivityMonitor] reference adapter.
///
/// Holds the current connectivity values and notifies listeners whenever they
/// change through [setInternetStatus] and [setConnectionType].
class InMemoryConnectivityMonitor implements ConnectivityMonitor {
  /// Creates a monitor with the provided initial values.
  InMemoryConnectivityMonitor({
    InternetStatus internetStatus = InternetStatus.connected,
    ConnectionType connectionType = ConnectionType.wifi,
  }) {
    _internetStatus = internetStatus;
    _connectionType = connectionType;
  }

  final StreamController<InternetStatus> _internetStatusController =
      StreamController<InternetStatus>.broadcast();
  final StreamController<ConnectionType> _connectionTypeController =
      StreamController<ConnectionType>.broadcast();

  late InternetStatus _internetStatus;
  late ConnectionType _connectionType;
  bool _disposed = false;

  @override
  InternetStatus get internetStatus => _internetStatus;

  @override
  ConnectionType get connectionType => _connectionType;

  @override
  Stream<InternetStatus> get onInternetStatusChanged =>
      _internetStatusController.stream;

  @override
  Stream<ConnectionType> get onConnectionTypeChanged =>
      _connectionTypeController.stream;

  /// Updates the internet status and notifies listeners when it changed.
  void setInternetStatus(InternetStatus status) {
    if (_disposed || status == _internetStatus) {
      return;
    }
    _internetStatus = status;
    _internetStatusController.add(status);
  }

  /// Updates the connection type and notifies listeners when it changed.
  void setConnectionType(ConnectionType type) {
    if (_disposed || type == _connectionType) {
      return;
    }
    _connectionType = type;
    _connectionTypeController.add(type);
  }

  @override
  Future<void> refresh() async {
    if (_disposed) {
      return;
    }
    _internetStatusController.add(_internetStatus);
    _connectionTypeController.add(_connectionType);
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _internetStatusController.close();
    await _connectionTypeController.close();
  }
}

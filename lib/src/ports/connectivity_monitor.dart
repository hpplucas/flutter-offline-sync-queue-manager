/// Internet reachability status.
enum InternetStatus {
  /// The device can reach the internet.
  connected,

  /// The device cannot reach the internet.
  disconnected,
}

/// The active connection type.
enum ConnectionType {
  /// No connection.
  none,

  /// A Wi-Fi connection.
  wifi,

  /// A mobile data connection.
  mobile,

  /// A wired connection.
  ethernet,

  /// Any other connection type.
  other,
}

/// Provides the current connectivity values and notifies consumers on change.
abstract class ConnectivityMonitor {
  /// The current internet reachability status.
  InternetStatus get internetStatus;

  /// The current connection type.
  ConnectionType get connectionType;

  /// Emits the new internet status whenever it changes.
  Stream<InternetStatus> get onInternetStatusChanged;

  /// Emits the new connection type whenever it changes.
  Stream<ConnectionType> get onConnectionTypeChanged;

  /// Re-reads the current connectivity values.
  Future<void> refresh();

  /// Releases any resources held by the monitor.
  Future<void> dispose();
}
